import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../food/models/food_model.dart';
import '../../food/repositories/food_repository.dart';
import 'admin_campus_provider.dart';

final adminChefsListProvider = FutureProvider<List<KitchenChef>>((ref) async {
  final rows = await Supabase.instance.client
      .from('kitchen_chefs')
      .select()
      .inCampus(ref.watch(adminCampusProvider))
      .order('rating', ascending: false)
      .limit(200);
  return rows.map(KitchenChef.fromJson).toList();
});

final adminAllFoodItemsProvider = FutureProvider<List<FoodItem>>((ref) async {
  final repo = ref.watch(foodRepositoryProvider);
  return repo.getFoodItems();
});

class AdminFoodController extends StateNotifier<AsyncValue<void>> {
  final Ref ref;
  AdminFoodController(this.ref) : super(const AsyncValue.data(null));

  Future<bool> toggleKitchenStatus(String kitchenId, bool isCurrentlyOpen) async {
    try {
      await Supabase.instance.client.from('kitchen_chefs').update({
        'is_open_now': !isCurrentlyOpen,
      }).eq('id', kitchenId);
      ref.invalidate(adminChefsListProvider);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteChef(String kitchenId) async {
    try {
      await Supabase.instance.client.from('kitchen_chefs').delete().eq('id', kitchenId);
      ref.invalidate(adminChefsListProvider);
      return true;
    } catch (_) {
      return false;
    }
  }
}

final adminFoodControllerProvider =
    StateNotifierProvider<AdminFoodController, AsyncValue<void>>((ref) {
  return AdminFoodController(ref);
});
