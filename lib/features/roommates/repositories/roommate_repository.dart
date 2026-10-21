import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/roommate_model.dart';

final roommateRepositoryProvider = Provider<RoommateRepository>((ref) {
  return RoommateRepository(Supabase.instance.client);
});

class RoommateRepository {
  final SupabaseClient _client;

  RoommateRepository(this._client);

  Future<RoommateRequest?> getRequestById(String id) async {
    try {
      final res = await _client.from('roommate_requests').select().eq('id', id).maybeSingle();
      if (res != null) return RoommateRequest.fromJson(res);
      return null;
    } catch (_) {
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
      final list = (response as List<dynamic>)
          .map((json) => RoommateRequest.fromJson(json as Map<String, dynamic>))
          .toList();

      return list;
    } catch (_) {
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
}
