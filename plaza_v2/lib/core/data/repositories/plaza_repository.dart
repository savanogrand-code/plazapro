import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/models.dart';
import '../models/post_check.dart';
import '../models/review.dart';
import 'cloudinary_uploader.dart';

/// Where post photos are kept, by kind of post.
enum PhotoFolder { marketplace, listings, roommates, events, services, food }

/// Single data gateway for Phase 1. Every query is scoped to the campus and
/// relies on the RLS policies already live on the server.
class PlazaRepository {
  PlazaRepository(this._db, this.campusId);
  final SupabaseClient _db;

  /// The campus being looked at. New posts go to the poster's own campus.
  final String campusId;
  Future<String> _homeCampus() async => (await profile(uid!))?.campusId ?? campusId;

  String? get uid => _db.auth.currentUser?.id;

  // ── Profiles ────────────────────────────────────────────
  /// Columns anyone may read (see supabase/privacy_policies.sql). Private
  /// ones (phone, email, KYC links…) come only from get_my_profile().
  static const publicProfileCols =
      'id,full_name,avatar_url,bio,faculty,department,level,role,campus_id,is_verified,verification_status,created_at';

  Future<Profile?> profile(String id) async {
    if (id == uid) {
      final rows = await _db.rpc('get_my_profile') as List;
      return rows.isEmpty ? null : Profile.fromJson(Map<String, dynamic>.from(rows.first as Map));
    }
    final row = await _db.from('profiles').select(publicProfileCols).eq('id', id).maybeSingle();
    return row == null ? null : Profile.fromJson(row);
  }

  Future<Map<String, Profile>> profiles(Iterable<String> ids) async {
    final unique = ids.toSet().toList();
    if (unique.isEmpty) return {};
    final rows = await _db.from('profiles').select(publicProfileCols).inFilter('id', unique);
    return {for (final r in rows) r['id'] as String: Profile.fromJson(r)};
  }

  Future<void> updateProfile(Map<String, dynamic> patch) async {
    await _db.from('profiles').update(patch).eq('id', uid!);
  }

  // ── Housing ─────────────────────────────────────────────
  Future<List<HousingListing>> housing({String? category, bool verifiedOnly = false, String? query, int limit = 40}) async {
    var q = _db.from('listings').select().eq('campus_id', campusId).eq('status', 'active');
    if (category != null) q = q.eq('category', category);
    if (verifiedOnly) q = q.eq('is_verified', true);
    if (query != null && query.trim().isNotEmpty) q = q.ilike('title', '%${_escape(query)}%');
    final rows = await q
        .order('boosted_at', ascending: false) // running boosts, newest first (paid_rules.sql)
        .order('created_at', ascending: false)
        .limit(limit);
    return rows.map(HousingListing.fromJson).toList();
  }

  Future<HousingListing?> housingById(String id) async {
    final r = await _db.from('listings').select().eq('id', id).maybeSingle();
    return r == null ? null : HousingListing.fromJson(r);
  }

  Future<String> createHousing(Map<String, dynamic> data) async {
    final r = await _db
        .from('listings')
        .insert({...data, 'owner_id': uid, 'campus_id': await _homeCampus(), 'status': 'active'})
        .select('id')
        .single();
    return r['id'] as String;
  }

  // ── Marketplace ─────────────────────────────────────────
  Future<List<MarketItem>> market({String? category, String? query, int limit = 40}) async {
    var q = _db.from('marketplace_listings').select().eq('campus_id', campusId).inFilter('status', ['active', 'sold']);
    if (category != null) q = q.eq('category', category);
    if (query != null && query.trim().isNotEmpty) q = q.ilike('title', '%${_escape(query)}%');
    final rows = await q
        .order('boosted_at', ascending: false) // running boosts, newest first (paid_rules.sql)
        .order('created_at', ascending: false)
        .limit(limit);
    return rows.map(MarketItem.fromJson).toList();
  }

  Future<MarketItem?> marketById(String id) async {
    final r = await _db.from('marketplace_listings').select().eq('id', id).maybeSingle();
    return r == null ? null : MarketItem.fromJson(r);
  }

  Future<String> createMarketItem(Map<String, dynamic> data) async {
    final r = await _db
        .from('marketplace_listings')
        .insert({...data, 'seller_id': uid, 'campus_id': await _homeCampus(), 'status': 'active'})
        .select('id')
        .single();
    return r['id'] as String;
  }

  // ── Your own posts ──────────────────────────────────────
  /// Saves changes to one of your posts. Fails when nothing was saved, e.g. it was deleted meanwhile.
  Future<void> updateListing(ListingKind kind, String id, Map<String, dynamic> data) =>
      _db.from(kind == ListingKind.housing ? 'listings' : 'marketplace_listings').update(data).eq('id', id).select('id').single();

  Future<List<Listing>> myListings() async {
    final h = await _db.from('listings').select().eq('owner_id', uid!).order('created_at', ascending: false);
    final m = await _db.from('marketplace_listings').select().eq('seller_id', uid!).order('created_at', ascending: false);
    final all = <Listing>[...h.map(HousingListing.fromJson), ...m.map(MarketItem.fromJson)];
    all.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return all;
  }

  /// Someone's listings that are open now, on any campus.
  Future<List<Listing>> activeListingsOf(String id) async {
    final (h, m) = await (
      _db.from('listings').select().eq('owner_id', id).eq('status', 'active'),
      _db.from('marketplace_listings').select().eq('seller_id', id).eq('status', 'active'),
    ).wait;
    return <Listing>[...h.map(HousingListing.fromJson), ...m.map(MarketItem.fromJson)]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// Reviews of someone from completed deals. A few older ones have no deal behind them, so they don't count.
  Future<List<Review>> dealReviewsOf(String id) async {
    final rows = await _db
        .from('reviews')
        .select('id,reviewer_id,rating,comment,created_at')
        .eq('reviewee_id', id)
        .not('deal_id', 'is', null)
        .order('created_at', ascending: false);
    return rows.map(Review.fromJson).toList();
  }

  // ── Blocking ────────────────────────────────────────────
  /// The people I blocked. The server also stops messages both ways.
  Future<Set<String>> blockedIds() async {
    if (uid == null) return {};
    final rows = await _db.from('blocked_users').select('blocked_id').eq('blocker_id', uid!);
    return {for (final r in rows) r['blocked_id'] as String};
  }

  Future<void> setBlocked(String person, bool on) => _db.rpc('block_person', params: {'p_person': person, 'p_on': on});

  // ── "Still available?" ──────────────────────────────────
  Future<List<PostCheck>> postChecks() async {
    if (uid == null) return [];
    final rows = await _db.rpc('my_post_checks') as List;
    return rows.map((r) => PostCheck.fromJson(Map<String, dynamic>.from(r as Map))).toList();
  }

  Future<void> answerPostCheck(PostCheck p, bool here) => _db.rpc('answer_post_check', params: {'p_section': p.section, 'p_id': p.id, 'p_here': here});

  // ── Deleting the account ────────────────────────────────
  /// Why it can't be deleted yet, or null.
  Future<String?> deleteProblem() async {
    final r = await _db.rpc('delete_problem');
    final row = r is List ? r.firstOrNull : r;
    return (row as Map?)?['message'] as String?;
  }

  Future<void> deleteAccount(String word) => _db.rpc('delete_my_account', params: {'p_word': word});

  // ── Favorites ───────────────────────────────────────────
  Future<Set<String>> favoriteKeys() async {
    if (uid == null) return {};
    final rows = await _db.from('favorites').select('listing_id, listing_type').eq('user_id', uid!);
    return rows.map((r) => Favorite.fromJson(r).key).toSet();
  }

  Future<void> setFavorite(Listing l, bool on) async {
    final type = l.kind.name;
    if (on) {
      await _db.from('favorites').insert({'user_id': uid, 'listing_id': l.id, 'listing_type': type});
    } else {
      await _db.from('favorites').delete().eq('user_id', uid!).eq('listing_id', l.id).eq('listing_type', type);
    }
  }

  Future<List<Listing>> favoriteListings() async {
    if (uid == null) return [];
    final rows = await _db.from('favorites').select('listing_id, listing_type').eq('user_id', uid!).order('created_at', ascending: false);
    final favs = rows.map(Favorite.fromJson).toList();
    final hIds = favs.where((f) => f.listingType == 'housing').map((f) => f.listingId).toList();
    final mIds = favs.where((f) => f.listingType == 'marketplace').map((f) => f.listingId).toList();
    final h = hIds.isEmpty ? const [] : await _db.from('listings').select().inFilter('id', hIds);
    final m = mIds.isEmpty ? const [] : await _db.from('marketplace_listings').select().inFilter('id', mIds);
    return [...h.map((r) => HousingListing.fromJson(r)), ...m.map((r) => MarketItem.fromJson(r))];
  }

  // ── Chat ────────────────────────────────────────────────
  Stream<List<Conversation>> conversations() {
    final me = uid!;
    return _db.from('conversations').stream(primaryKey: ['id']).map((rows) {
      final list = rows
          .where((r) => r['participant_1'] == me || r['participant_2'] == me)
          .map(Conversation.fromJson)
          .toList()
        ..sort((a, b) => b.sortKey.compareTo(a.sortKey));
      return list;
    });
  }

  Stream<List<Message>> messages(String conversationId) => _db
      .from('messages')
      .stream(primaryKey: ['id'])
      .eq('conversation_id', conversationId)
      .order('created_at', ascending: true) // oldest first; the default is newest first
      .map((rows) => rows.map(Message.fromJson).toList());

  Future<Conversation> openConversation({required Listing listing}) async {
    final me = uid!;
    final other = listing.ownerId;
    final existing = await _db
        .from('conversations')
        .select()
        .or('and(participant_1.eq.$me,participant_2.eq.$other),and(participant_1.eq.$other,participant_2.eq.$me)')
        .limit(1)
        .maybeSingle();
    if (existing != null) {
      await _db.from('conversations').update({
        'listing_id': listing.id,
        'listing_type': listing.kind.name,
      }).eq('id', existing['id']);
      return Conversation.fromJson({...existing, 'listing_id': listing.id, 'listing_type': listing.kind.name});
    }
    final sorted = [me, other]..sort();
    final row = await _db
        .from('conversations')
        .insert({
          'listing_id': listing.id,
          'listing_type': listing.kind.name,
          'participant_1': sorted[0],
          'participant_2': sorted[1],
        })
        .select()
        .single();
    return Conversation.fromJson(row);
  }

  Future<Conversation?> conversationById(String id) async {
    final r = await _db.from('conversations').select().eq('id', id).maybeSingle();
    return r == null ? null : Conversation.fromJson(r);
  }

  Future<void> send(String conversationId, String text) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    await _db.from('messages').insert({'conversation_id': conversationId, 'sender_id': uid, 'content': clean});
    await _db.from('conversations').update({
      'last_message_text': clean,
      'last_message_sender_id': uid,
      'last_message_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', conversationId);
  }

  Future<void> markRead(String conversationId) async {
    await _db.from('messages').update({'is_read': true}).eq('conversation_id', conversationId).neq('sender_id', uid!).eq('is_read', false);
    // The alert about it has done its job too
    await _db.from('notifications').update({'is_read': true}).eq('user_id', uid!).eq('type', 'chat').eq('is_read', false).eq('data->>conversation_id', conversationId);
  }

  /// Works only for people in the chat; the storage rules decide.
  Future<String> chatFileLink(String path) => _db.storage.from('chat-media').createSignedUrl(path, 3600);

  // ── Storage ─────────────────────────────────────────────
  /// Post photos, already made ready by preparePhoto. They go to Cloudinary, or to our own
  /// storage when Cloudinary can't be reached.
  Future<String> uploadPhoto(Uint8List jpeg, {required PhotoFolder folder}) async {
    final name = '${DateTime.now().microsecondsSinceEpoch}.jpg';
    final cdn = await CloudinaryUploader.uploadImage(jpeg, fileName: name, folder: 'plaza/${folder.name}');
    if (cdn != null) return cdn;
    final bucket = _db.storage.from(folder == PhotoFolder.marketplace ? 'marketplace-photos' : 'listing-photos');
    await bucket.uploadBinary('$uid/$name', jpeg, fileOptions: const FileOptions(contentType: 'image/jpeg'));
    return bucket.getPublicUrl('$uid/$name');
  }

  Future<void> uploadAvatar(Uint8List jpeg) async {
    final key = '$uid-${DateTime.now().millisecondsSinceEpoch}.jpg';
    final bucket = _db.storage.from('avatars');
    await bucket.uploadBinary(key, jpeg, fileOptions: const FileOptions(contentType: 'image/jpeg'));
    await _db.from('profiles').update({'avatar_url': bucket.getPublicUrl(key)}).eq('id', uid!);
  }

  // ── Verification (KYC) ──────────────────────────────────
  /// Uploads to the private `verification-docs` bucket and returns the
  /// object path. Admins view it through short-lived signed URLs.
  Future<String> uploadKycDocument(String docType, Uint8List jpeg) async {
    final key = '$uid/$docType-${DateTime.now().millisecondsSinceEpoch}.jpg';
    await _db.storage.from('verification-docs').uploadBinary(key, jpeg, fileOptions: const FileOptions(contentType: 'image/jpeg'));
    return key;
  }

  Future<KycSubmission?> myKyc() async {
    if (uid == null) return null;
    try {
      final r = await _db.from('user_kyc').select().eq('user_id', uid!).maybeSingle();
      return r == null ? null : KycSubmission.fromJson(r);
    } catch (_) {
      return null; // table unreadable under RLS: fall back to profile status
    }
  }

  Future<void> submitKyc(Map<String, String> fields) async {
    await _db.from('user_kyc').upsert({
      'user_id': uid,
      'status': 'pending',
      'submitted_at': DateTime.now().toUtc().toIso8601String(),
      ...fields,
    });
    // The database does this too (kyc_rules.sql)
    try {
      await _db.from('profiles').update({'verification_status': 'pending'}).eq('id', uid!);
    } catch (_) {}
    // Photos from earlier tries aren't needed any more. The database keeps the ones in review.
    try {
      final bucket = _db.storage.from('verification-docs');
      final old = [for (final f in await bucket.list(path: uid)) '$uid/${f.name}']..removeWhere(fields.values.contains);
      if (old.isNotEmpty) await bucket.remove(old);
    } catch (_) {}
  }

  static String _escape(String s) => s.replaceAll(RegExp(r'[%_,()]'), ' ').trim();
}

