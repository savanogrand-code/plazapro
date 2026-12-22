import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/roommate_model.dart';
import '../../../core/services/plaza_cache_service.dart';

final roommateRepositoryProvider = Provider<RoommateRepository>((ref) {
  return RoommateRepository(Supabase.instance.client);
});

class RoommateRepository {
  final SupabaseClient _client;

  RoommateRepository(this._client);

  Future<RoommateRequest?> getRequestById(String id) async {
    try {
      final res = await _client.from('roommate_requests').select().eq('id', id).maybeSingle();
      if (res != null) {
        unawaited(PlazaCacheService.set('roommate_request_$id', res, ttl: const Duration(hours: 1)));
        return RoommateRequest.fromJson(res);
      }
      return null;
    } catch (_) {
      final cached = await PlazaCacheService.get(
        'roommate_request_$id',
        parser: (json) => RoommateRequest.fromJson(json as Map<String, dynamic>),
      );
      if (cached != null) return cached;
      return null;
    }
  }

  Future<List<RoommateRequest>> getRoommateRequests({
    String? campusId,
    bool? hasRoom,
    String? gender,
    String? location,
    String? level,
    int? maxBudget,
    int limit = 30,
  }) async {
    final cacheKey = 'roommate_requests_${campusId ?? "fulafia"}';
    try {
      var query = _client.from('roommate_requests').select().eq('status', 'active');
      if (campusId != null && campusId.isNotEmpty) {
        query = query.eq('campus_id', campusId);
      }
      if (hasRoom != null) {
        query = query.eq('has_room', hasRoom);
      }
      if (gender != null && gender != 'All' && gender.isNotEmpty) {
        query = query.eq('gender', gender);
      }
      if (level != null && level != 'All' && level.isNotEmpty) {
        query = query.eq('level', level);
      }
      if (maxBudget != null && maxBudget > 0) {
        query = query.lte('budget_max', maxBudget);
      }
      if (location != null && location.isNotEmpty) {
        query = query.ilike('preferred_location', '%$location%');
      }

      final response = await query.order('created_at', ascending: false).limit(limit);
      if ((gender == null || gender == 'All') && (location == null || location.isEmpty)) {
        unawaited(PlazaCacheService.set(cacheKey, response, ttl: const Duration(minutes: 30)));
      }
      final list = (response as List<dynamic>)
          .map((json) => RoommateRequest.fromJson(json as Map<String, dynamic>))
          .toList();

      return list;
    } catch (_) {
      final cached = await PlazaCacheService.getList(
        cacheKey,
        itemParser: (json) => RoommateRequest.fromJson(json),
      );
      if (cached != null && cached.isNotEmpty) return cached;
      return [];
    }
  }

  Future<RoommateRequest?> createRoommateRequest(Map<String, dynamic> data) async {
    try {
      final res = await _client.from('roommate_requests').insert(data).select().single();
      return RoommateRequest.fromJson(res);
    } catch (e) {
      rethrow;
    }
  }

  Future<List<RoommateRequest>> getMyRoommateRequests(String userId) async {
    try {
      final res = await _client
          .from('roommate_requests')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);
      final list = (res as List<dynamic>)
          .map((json) => RoommateRequest.fromJson(json as Map<String, dynamic>))
          .toList();
      return list;
    } catch (_) {
      return [];
    }
  }

  Future<void> updateRoommateStatus(String id, String status) async {
    try {
      await _client.from('roommate_requests').update({'status': status}).eq('id', id);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> deleteRoommateRequest(String id) async {
    try {
      await _client.from('roommate_requests').delete().eq('id', id);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> saveUserLifestyleHabits(String userId, RoommateHabits habits) async {
    try {
      await _client.from('profiles').update({
        'lifestyle_habits': habits.toJson(),
      }).eq('id', userId);
    } catch (e) {
      rethrow;
    }
  }

  Future<RoommateHandshake> sendHandshakeRequest({
    required String requestId,
    required String senderId,
    required String receiverId,
    required int compatibilityScore,
    required List<String> sharedHighlights,
    String? introNote,
  }) async {
    try {
      final payload = {
        'request_id': requestId,
        'sender_id': senderId,
        'receiver_id': receiverId,
        'status': 'pending',
        'intro_note': introNote,
        'compatibility_score': compatibilityScore,
        'shared_highlights': sharedHighlights,
        'created_at': DateTime.now().toIso8601String(),
      };

      final res = await _client.from('roommate_handshakes').insert(payload).select().single();
      return RoommateHandshake.fromJson(res);
    } catch (e) {
      rethrow;
    }
  }

  Future<List<RoommateHandshake>> getHandshakesForUser(String userId) async {
    try {
      final res = await _client
          .from('roommate_handshakes')
          .select('''
            *,
            sender:profiles!roommate_handshakes_sender_id_fkey(full_name, avatar_url),
            receiver:profiles!roommate_handshakes_receiver_id_fkey(full_name, avatar_url),
            request:roommate_requests(*)
          ''')
          .or('sender_id.eq.$userId,receiver_id.eq.$userId')
          .order('created_at', ascending: false);

      final list = await Future.wait((res as List<dynamic>).map((json) async {
        final map = Map<String, dynamic>.from(json as Map);
        final sender = map['sender'] as Map<String, dynamic>?;
        final receiver = map['receiver'] as Map<String, dynamic>?;

        map['sender_name'] = sender?['full_name'];
        map['sender_avatar'] = sender?['avatar_url'];
        map['receiver_name'] = receiver?['full_name'];
        map['receiver_avatar'] = receiver?['avatar_url'];

        // Phone numbers are shared only once a request is accepted.
        if (map['status'] == 'accepted') {
          final sent = map['sender_id'] == userId;
          map[sent ? 'receiver_phone' : 'sender_phone'] = await _client.rpc(
            'get_contact_phone',
            params: {'p_user': sent ? map['receiver_id'] : map['sender_id']},
          );
        }

        return RoommateHandshake.fromJson(map);
      }));

      return list;
    } catch (_) {
      return [];
    }
  }

  Future<void> updateHandshakeStatus({
    required String handshakeId,
    required String status,
    String? chatThreadId,
  }) async {
    try {
      final updates = <String, dynamic>{
        'status': status,
        'updated_at': DateTime.now().toIso8601String(),
      };
      if (status == 'accepted') {
        updates['accepted_at'] = DateTime.now().toIso8601String();
      }
      if (chatThreadId != null) {
        updates['chat_thread_id'] = chatThreadId;
      }

      await _client.from('roommate_handshakes').update(updates).eq('id', handshakeId);
    } catch (e) {
      rethrow;
    }
  }
}
