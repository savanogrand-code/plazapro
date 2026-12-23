import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/food_model.dart';
import '../../../core/services/plaza_cache_service.dart';

final foodRepositoryProvider = Provider<FoodRepository>((ref) {
  return FoodRepository(Supabase.instance.client);
});

class FoodRepository {
  final SupabaseClient _client;

  FoodRepository(this._client);

  Future<List<KitchenChef>> getChefs({int limit = 20}) async {
    try {
      final res = await _client
          .from('kitchen_chefs')
          .select()
          .eq('status', 'active')
          .order('rating', ascending: false)
          .limit(limit);
      unawaited(PlazaCacheService.set('food_chefs_feed', res, ttl: const Duration(hours: 1)));
      final list = (res as List<dynamic>)
          .map((json) => KitchenChef.fromJson(json as Map<String, dynamic>))
          .toList();
      return list;
    } catch (_) {
      final cached = await PlazaCacheService.getList(
        'food_chefs_feed',
        itemParser: (json) => KitchenChef.fromJson(json),
      );
      if (cached != null && cached.isNotEmpty) return cached;
      return [];
    }
  }

  Future<List<FoodItem>> getFoodItems({
    FoodCategory? category,
    String? searchQuery,
    String? kitchenId,
    int limit = 30,
  }) async {
    final cacheKey = 'food_items_${kitchenId ?? "all"}';
    try {
      var query = _client.from('food_items').select().eq('is_available', true);
      if (category != null && category != FoodCategory.other) {
        query = query.eq('category', category.name);
      }
      if (kitchenId != null) {
        query = query.eq('kitchen_id', kitchenId);
      }

      final res = await query.limit(limit);
      if (category == null && (searchQuery == null || searchQuery.isEmpty)) {
        unawaited(PlazaCacheService.set(cacheKey, res, ttl: const Duration(minutes: 30)));
      }
      final list = (res as List<dynamic>)
          .map((json) => FoodItem.fromJson(json as Map<String, dynamic>))
          .toList();
      return list;
    } catch (_) {
      final cached = await PlazaCacheService.getList(
        cacheKey,
        itemParser: (json) => FoodItem.fromJson(json),
      );
      if (cached != null && cached.isNotEmpty) return cached;
      return [];
    }
  }

  Future<KitchenChef?> getChefById(String id) async {
    try {
      final res = await _client
          .from('kitchen_chefs')
          .select()
          .eq('id', id)
          .maybeSingle();
      if (res != null) {
        unawaited(PlazaCacheService.set('food_chef_$id', res, ttl: const Duration(hours: 1)));
        return KitchenChef.fromJson(res);
      }
      return null;
    } catch (_) {
      final cached = await PlazaCacheService.get(
        'food_chef_$id',
        parser: (json) => KitchenChef.fromJson(json as Map<String, dynamic>),
      );
      if (cached != null) return cached;
      return null;
    }
  }
}
