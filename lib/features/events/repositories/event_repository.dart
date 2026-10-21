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
    final randCode = 'PLZ-EVT-${1000 + Random().nextInt(8999)}';
    final ticketData = <String, dynamic>{
      'id': 'tkt-${DateTime.now().millisecondsSinceEpoch}',
      'event_id': event.id,
      'event_title': event.title,
      'venue': event.venue,
      'event_date': event.eventDate.toIso8601String(),
      'time_string': event.timeString,
      'banner_url': event.bannerUrl,
      'user_id': userId,
      'user_name': userName,
      'ticket_type': ticketType,
      'price_paid': pricePaid,
      'ticket_code': randCode,
      'status': 'valid',
      'purchased_at': DateTime.now().toIso8601String(),
    };

    try {
      final res = await _client.from('event_tickets').insert(ticketData).select().single();
      final ticket = EventTicket.fromJson(res);

      // Trigger Resend Event Ticket Confirmation Email in background
      try {
        final email = _client.auth.currentUser?.email;
        if (email != null && email.isNotEmpty) {
          ResendService.sendEventTicketEmail(
            toEmail: email,
            userName: userName,
            eventTitle: event.title,
            venue: event.venue,
            eventDate: event.eventDate,
            timeString: event.timeString ?? '4:00 PM',
            ticketCode: randCode,
            ticketType: ticketType,
            pricePaid: pricePaid,
          );
        }
      } catch (_) {}

      return ticket;
    } catch (e) {
      rethrow;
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
