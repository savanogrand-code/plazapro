import 'package:supabase_flutter/supabase_flutter.dart';
import '../../feed.dart' show feedPage;
import '../models/models.dart';
import '../models/social.dart';

class SocialRepository {
  SocialRepository(this._db, this.campusId);
  final SupabaseClient _db;

  /// The campus being looked at. New posts go to the poster's own campus.
  final String campusId;
  String? get uid => _db.auth.currentUser?.id;

  // ── Roommates ───────────────────────────────────────────
  Future<List<RoommatePost>> roommates({bool? hasRoom, String? gender, int from = 0}) async {
    var q = _db.from('roommate_requests').select().eq('campus_id', campusId).eq('status', 'active');
    if (hasRoom != null) q = q.eq('has_room', hasRoom);
    if (gender != null) q = q.eq('gender', gender);
    final rows = await q.order('boosted_at', ascending: false).order('created_at', ascending: false).order('id').range(from, from + feedPage - 1);
    return rows.map(RoommatePost.fromJson).toList();
  }

  Future<RoommatePost?> roommateById(String id) async {
    final r = await _db.from('roommate_requests').select().eq('id', id).maybeSingle();
    return r == null ? null : RoommatePost.fromJson(r);
  }

  Future<RoommatePost?> myActiveRoommatePost() async {
    if (uid == null) return null;
    final r = await _db
        .from('roommate_requests')
        .select()
        .eq('user_id', uid!)
        .eq('status', 'active')
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return r == null ? null : RoommatePost.fromJson(r);
  }

  Future<String> createRoommatePost(Profile me, Map<String, dynamic> data) async {
    final r = await _db
        .from('roommate_requests')
        .insert({
          ...data,
          'user_id': uid,
          'campus_id': me.campusId ?? campusId,
          'user_name': me.displayName,
          'user_avatar': me.avatarUrl,
          'department': me.department,
          'level': me.level,
          'status': 'active',
        })
        .select('id')
        .single();
    final id = r['id'] as String;
    // One active post per person. Older ones close only once the new one is up, so a failure never leaves you with none.
    try {
      await _db.from('roommate_requests').update({'status': 'closed'}).eq('user_id', uid!).eq('status', 'active').neq('id', id);
    } catch (_) {}
    return id;
  }

  Future<void> closeRoommatePost(String id) =>
      _db.from('roommate_requests').update({'status': 'closed'}).eq('id', id);

  Future<void> sendHandshake({required RoommatePost to, required int score, required List<String> shared, String? note}) async {
    await _db.from('roommate_handshakes').insert({
      'request_id': to.id,
      'sender_id': uid,
      'receiver_id': to.userId,
      'status': 'pending',
      'intro_note': note,
      'compatibility_score': score,
      'shared_highlights': shared,
    });
  }

  Future<List<Handshake>> handshakes() async {
    if (uid == null) return [];
    final rows = await _db
        .from('roommate_handshakes')
        .select('*, sender:profiles!roommate_handshakes_sender_id_fkey(full_name, avatar_url), '
            'receiver:profiles!roommate_handshakes_receiver_id_fkey(full_name, avatar_url)')
        .or('sender_id.eq.$uid,receiver_id.eq.$uid')
        .order('created_at', ascending: false);
    // Phone numbers are private; the server releases the other person's
    // only once the request is accepted.
    await Future.wait(rows.where((r) => r['status'] == 'accepted').map((r) async {
      final theyAreSender = r['sender_id'] != uid;
      final other = (theyAreSender ? r['sender_id'] : r['receiver_id']) as String;
      final phone = await _db.rpc('get_contact_phone', params: {'p_user': other});
      final key = theyAreSender ? 'sender' : 'receiver';
      r[key] = {...?(r[key] as Map?)?.cast<String, dynamic>(), 'phone_number': phone};
    }));
    return rows.map(Handshake.fromJson).toList();
  }

  Future<void> respondHandshake(String id, bool accept) => _db.from('roommate_handshakes').update({
        'status': accept ? 'accepted' : 'declined',
        if (accept) 'accepted_at': DateTime.now().toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', id);

  // ── Events ──────────────────────────────────────────────
  Future<List<CampusEvent>> events({String? category, int from = 0}) async {
    var q = _db
        .from('campus_events')
        .select()
        .eq('campus_id', campusId)
        .eq('status', 'active')
        .gte('event_date', DateTime.now().subtract(const Duration(hours: 12)).toUtc().toIso8601String());
    if (category != null) q = q.eq('category', category);
    final rows = await q.order('boosted_at', ascending: false).order('event_date', ascending: true).order('id').range(from, from + feedPage - 1);
    return rows.map(CampusEvent.fromJson).toList();
  }

  Future<CampusEvent?> eventById(String id) async {
    final r = await _db.from('campus_events').select().eq('id', id).maybeSingle();
    return r == null ? null : CampusEvent.fromJson(r);
  }

  /// Paid events wait for an admin first; the database makes sure of it.
  /// [mustPay]: an admin set a posting fee, so it is saved but only goes up once it's paid for.
  Future<({String id, String status})> createEvent(Profile me, Map<String, dynamic> data, {bool mustPay = false}) async {
    final r = await _db
        .from('campus_events')
        .insert({
          ...data,
          'organizer_id': uid,
          'organizer_name': me.displayName,
          'organizer_avatar': me.avatarUrl,
          'campus_id': me.campusId ?? campusId,
          'status': mustPay ? 'awaiting_payment' : data['is_free'] == true ? 'active' : 'pending_approval',
        })
        .select('id,status')
        .single();
    return (id: r['id'] as String, status: r['status'] as String);
  }

  Future<List<EventTicket>> myTickets() async {
    if (uid == null) return [];
    final rows = await _db.from('event_tickets').select().eq('user_id', uid!).order('event_date', ascending: true);
    return rows.map(EventTicket.fromJson).toList();
  }

  /// Free RSVP through the `claim_free_event_ticket` RPC (see
  /// plaza_v2/supabase/claim_free_event_ticket.sql). Direct inserts into
  /// event_tickets are blocked by RLS since the 2026-11-15 hardening patch.
  Future<EventTicket> rsvpFree(String eventId, String userName) async {
    final res = await _db.rpc('claim_free_event_ticket', params: {'p_event_id': eventId, 'p_user_name': userName});
    return EventTicket.fromJson(Map<String, dynamic>.from(res as Map));
  }
}
