import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/event_model.dart';
import '../../../core/services/resend_service.dart';

final eventRepositoryProvider = Provider<EventRepository>((ref) {
  return EventRepository(Supabase.instance.client);
});

class EventRepository {
  final SupabaseClient _client;

  EventRepository(this._client);

  Future<CampusEvent?> getEventById(String id) async {
    try {
      final res = await _client.from('campus_events').select().eq('id', id).maybeSingle();
      if (res != null) return CampusEvent.fromJson(res);
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<List<CampusEvent>> getEvents({
    String? campusId,
    EventCategory? category,
    String? dateFilter, // 'all', 'this_week', 'upcoming'
    String? searchQuery,
    int limit = 30,
  }) async {
    try {
      var query = _client.from('campus_events').select().eq('status', 'active');
      if (campusId != null && campusId.isNotEmpty) {
        query = query.eq('campus_id', campusId);
      }
      if (category != null && category != EventCategory.other) {
        query = query.eq('category', category.name);
      }
      if (searchQuery != null && searchQuery.isNotEmpty) {
        query = query.ilike('title', '%$searchQuery%');
      }
      final response = await query.order('event_date', ascending: true).limit(limit);
      final list = (response as List<dynamic>)
          .map((json) => CampusEvent.fromJson(json as Map<String, dynamic>))
          .toList();

      return list;
    } catch (_) {
      return [];
    }
  }

  Future<List<EventTicket>> getUserTickets(String userId) async {
    try {
      final res = await _client
          .from('event_tickets')
          .select()
          .eq('user_id', userId)
          .order('purchased_at', ascending: false);
      final list = (res as List<dynamic>)
          .map((json) => EventTicket.fromJson(json as Map<String, dynamic>))
          .toList();
      return list;
    } catch (_) {
      return [];
    }
  }

  Future<EventTicket> bookTicket({
    required CampusEvent event,
    required String userId,
    required String userName,
    required String ticketType,
    required int pricePaid,
  }) async {
    final tickets = await bookMultipleTickets(
      event: event,
      userId: userId,
      userName: userName,
      ticketType: ticketType,
      pricePaid: pricePaid,
      quantity: 1,
    );
    return tickets.first;
  }

  Future<List<EventTicket>> bookMultipleTickets({
    required CampusEvent event,
    required String userId,
    required String userName,
    required String ticketType,
    required int pricePaid,
    int quantity = 1,
  }) async {
    final now = DateTime.now();
    final random = Random();
    final pricePerTicket = quantity > 0 ? (pricePaid / quantity).round() : pricePaid;

    final List<Map<String, dynamic>> ticketsPayload = [];
    for (int i = 0; i < quantity; i++) {
      final randSuffix = 1000 + random.nextInt(8999);
      final uniqueSalt = random.nextInt(99);
      final code = 'PLZ-EVT-$randSuffix-$uniqueSalt';
      final claimToken = 'CLM-${now.millisecondsSinceEpoch}-$i-${random.nextInt(9999)}';

      ticketsPayload.add({
        'event_id': event.id,
        'event_title': event.title,
        'venue': event.venue,
        'event_date': event.eventDate.toIso8601String(),
        'time_string': event.timeString,
        'banner_url': event.bannerUrl,
        'user_id': userId,
        'user_name': userName,
        'ticket_type': ticketType,
        'price_paid': pricePerTicket,
        'ticket_code': code,
        'claim_token': claimToken,
        'status': 'valid',
        'purchased_at': now.toIso8601String(),
      });
    }

    try {
      final res = await _client.from('event_tickets').insert(ticketsPayload).select();
      final list = (res as List<dynamic>)
          .map((json) => EventTicket.fromJson(json as Map<String, dynamic>))
          .toList();

      // Trigger Resend Event Ticket Confirmation Email in background
      try {
        final email = _client.auth.currentUser?.email;
        if (email != null && email.isNotEmpty && list.isNotEmpty) {
          ResendService.sendEventTicketEmail(
            toEmail: email,
            userName: userName,
            eventTitle: event.title,
            venue: event.venue,
            eventDate: event.eventDate,
            timeString: event.timeString ?? '4:00 PM',
            ticketCode: list.map((t) => t.ticketCode).join(', '),
            ticketType: ticketType,
            pricePaid: pricePaid,
          );
        }
      } catch (_) {}

      return list;
    } catch (e) {
      rethrow;
    }
  }

  Future<TicketCheckInResult> checkInTicketAtomic({
    required String ticketCode,
    required String eventId,
    String gateLabel = 'Main Gate',
    String? scannerId,
  }) async {
    try {
      final res = await _client.rpc('check_in_event_ticket', params: {
        'p_ticket_code': ticketCode.trim().toUpperCase(),
        'p_event_id': eventId,
        'p_gate_label': gateLabel,
        'p_scanner_id': scannerId,
      });
      return TicketCheckInResult.fromJson(Map<String, dynamic>.from(res as Map));
    } catch (e) {
      return TicketCheckInResult(
        success: false,
        status: 'error',
        message: 'Network or scanner error: ${e.toString()}',
      );
    }
  }

  Future<Map<String, dynamic>> verifyGatekeeperPin({
    required String eventId,
    required String pin,
  }) async {
    try {
      final res = await _client.rpc('verify_gatekeeper_pin', params: {
        'p_event_id': eventId,
        'p_pin': pin.trim(),
      });
      return Map<String, dynamic>.from(res as Map);
    } catch (e) {
      return {'valid': false, 'message': 'Verification failed: ${e.toString()}'};
    }
  }

  Future<Map<String, dynamic>> claimTicket({
    required String claimToken,
    required String recipientUserId,
    required String recipientUserName,
  }) async {
    try {
      final res = await _client.rpc('claim_event_ticket', params: {
        'p_claim_token': claimToken.trim(),
        'p_recipient_user_id': recipientUserId,
        'p_recipient_user_name': recipientUserName,
      });
      return Map<String, dynamic>.from(res as Map);
    } catch (e) {
      return {'success': false, 'message': 'Claim failed: ${e.toString()}'};
    }
  }

  Future<CampusEvent?> createEvent(Map<String, dynamic> data) async {
    try {
      final res = await _client.from('campus_events').insert(data).select().single();
      final organizerId = _client.auth.currentUser?.id;
      if (organizerId != null) {
        try {
          await _client.from('user_achievements').upsert({
            'user_id': organizerId,
            'badge_id': 'event_host',
          }, onConflict: 'user_id, badge_id');
        } catch (_) {}
      }
      return CampusEvent.fromJson(res);
    } catch (e) {
      rethrow;
    }
  }

  Future<List<CampusEvent>> getHostedEvents(String organizerId) async {
    try {
      final res = await _client
          .from('campus_events')
          .select()
          .eq('organizer_id', organizerId)
          .order('event_date', ascending: false);
      final list = (res as List<dynamic>)
          .map((json) => CampusEvent.fromJson(json as Map<String, dynamic>))
          .toList();
      return list;
    } catch (_) {
      return [];
    }
  }

  Future<List<EventTicket>> getEventAttendees(String eventId) async {
    try {
      final res = await _client
          .from('event_tickets')
          .select()
          .eq('event_id', eventId)
          .order('purchased_at', ascending: false);
      final list = (res as List<dynamic>)
          .map((json) => EventTicket.fromJson(json as Map<String, dynamic>))
          .toList();
      return list;
    } catch (_) {
      return [];
    }
  }

  Future<bool> checkInTicket(String ticketCode) async {
    try {
      await _client
          .from('event_tickets')
          .update({'status': 'used'})
          .eq('ticket_code', ticketCode.trim().toUpperCase());
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> updateEventStatus(String eventId, String newStatus) async {
    try {
      await _client.from('campus_events').update({'status': newStatus}).eq('id', eventId);
    } catch (e) {
      rethrow;
    }
  }
}
