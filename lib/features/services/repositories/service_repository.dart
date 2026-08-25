import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/service_model.dart';

final serviceRepositoryProvider = Provider<ServiceRepository>((ref) {
  return ServiceRepository(Supabase.instance.client);
});

class ServiceRepository {
  final SupabaseClient _client;

  ServiceRepository(this._client);

  Future<CampusService?> getServiceById(String id) async {
    try {
      final res = await _client
          .from('campus_services')
          .select()
          .eq('id', id)
          .maybeSingle();
      if (res != null) return CampusService.fromJson(res);
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<List<CampusService>> getServices({
    ServiceCategory? category,
    String? deliveryType,
    String? searchQuery,
    int? maxPrice,
    int limit = 25,
  }) async {
    try {
      var query = _client.from('campus_services').select().eq('status', 'active');

      if (category != null) {
        query = query.eq('category', category.name);
      }
      if (deliveryType != null && deliveryType != 'all') {
        query = query.eq('delivery_type', deliveryType);
      }

      final res = await query.order('created_at', ascending: false).limit(limit);
      final list = (res as List<dynamic>)
          .map((json) => CampusService.fromJson(json as Map<String, dynamic>))
          .toList();

      return list;
    } catch (_) {
      return [];
    }
  }

  Future<List<CampusService>> getMyServices(String providerId) async {
    try {
      final res = await _client
          .from('campus_services')
          .select()
          .eq('provider_id', providerId)
          .order('created_at', ascending: false);
      final list = (res as List<dynamic>)
          .map((json) => CampusService.fromJson(json as Map<String, dynamic>))
          .toList();
      return list;
    } catch (_) {
      return [];
    }
  }

  Future<CampusService?> createService(Map<String, dynamic> data) async {
    try {
      final res = await _client.from('campus_services').insert(data).select().single();
      return CampusService.fromJson(res);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> deleteService(String id) async {
    try {
      await _client.from('campus_services').delete().eq('id', id);
    } catch (e) {
      rethrow;
    }
  }
}
