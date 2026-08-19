import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../food/models/food_model.dart';
import '../../food/repositories/food_repository.dart';

final adminChefsListProvider = FutureProvider<List<KitchenChef>>((ref) async {
  final repo = ref.watch(foodRepositoryProvider);
  return repo.getChefs();
});

final adminAllFoodItemsProvider = FutureProvider<List<FoodItem>>((ref) async {
  final repo = ref.watch(foodRepositoryProvider);
  return repo.getFoodItems();
});

class AdminFoodController extends StateNotifier<AsyncValue<void>> {
  final Ref ref;
  AdminFoodController(this.ref) : super(const AsyncValue.data(null));

  // In real Supabase, this would update is_open_now / status column
  void toggleKitchenStatus(String kitchenId) {
    // Invalidate chefs list
    ref.invalidate(adminChefsListProvider);
  }
}

final adminFoodControllerProvider =
    StateNotifierProvider<AdminFoodController, AsyncValue<void>>((ref) {
  return AdminFoodController(ref);
});
