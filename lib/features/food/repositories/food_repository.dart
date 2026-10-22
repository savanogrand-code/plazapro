import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/food_model.dart';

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
          .order('rating', ascending: false)
          .limit(limit);
      final list = (res as List<dynamic>)
          .map((json) => KitchenChef.fromJson(json as Map<String, dynamic>))
          .toList();
      return list;
    } catch (_) {
      return [];
    }
  }

  Future<List<FoodItem>> getFoodItems({
    FoodCategory? category,
    String? searchQuery,
    String? kitchenId,
    int limit = 30,
  }) async {
    try {
      var query = _client.from('food_items').select().eq('is_available', true);
      if (category != null && category != FoodCategory.other) {
        query = query.eq('category', category.name);
      }
      if (kitchenId != null) {
        query = query.eq('kitchen_id', kitchenId);
      }

      final res = await query.limit(limit);
      final list = (res as List<dynamic>)
          .map((json) => FoodItem.fromJson(json as Map<String, dynamic>))
          .toList();
      return list;
    } catch (_) {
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
      if (res == null) return null;
      return KitchenChef.fromJson(res);
    } catch (_) {
      return null;
    }
  }
}
