import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:plaza/core/utils/currency_helper.dart';
import '../models/food_model.dart';
import '../repositories/food_repository.dart';

final foodCategoryFilterProvider = StateProvider<FoodCategory?>((ref) => null);
final foodSearchQueryProvider = StateProvider<String>((ref) => '');

final chefsFeedProvider = FutureProvider<List<KitchenChef>>((ref) async {
  final repo = ref.watch(foodRepositoryProvider);
  return repo.getChefs();
});

final foodFeedProvider = FutureProvider<List<FoodItem>>((ref) async {
  final repo = ref.watch(foodRepositoryProvider);
  final cat = ref.watch(foodCategoryFilterProvider);
  final search = ref.watch(foodSearchQueryProvider);

  return repo.getFoodItems(category: cat, searchQuery: search);
});

final kitchenItemsProvider =
    FutureProvider.family<List<FoodItem>, String>((ref, kitchenId) async {
  final repo = ref.watch(foodRepositoryProvider);
  return repo.getFoodItems(kitchenId: kitchenId);
});

class FoodCartNotifier extends StateNotifier<List<FoodCartItem>> {
  FoodCartNotifier() : super([]);

  void addToCart({
    required FoodItem item,
    int quantity = 1,
    List<FoodExtraOption> selectedExtras = const [],
    String specialInstructions = '',
  }) {
    // Ensure single-kitchen cart integrity: do not mix orders from different kitchens
    if (state.isNotEmpty && state.first.item.kitchenId != item.kitchenId) {
      state = [];
    }

    bool areExtrasEqual(List<FoodExtraOption> a, List<FoodExtraOption> b) {
      if (a.length != b.length) return false;
      final aNames = a.map((e) => '${e.name}:${e.price}').toList()..sort();
      final bNames = b.map((e) => '${e.name}:${e.price}').toList()..sort();
      for (int i = 0; i < aNames.length; i++) {
        if (aNames[i] != bNames[i]) return false;
      }
      return true;
    }

    // Check if item with exact same customizations already exists
    final index = state.indexWhere((c) =>
        c.item.id == item.id &&
        areExtrasEqual(c.selectedExtras, selectedExtras) &&
        c.specialInstructions.trim() == specialInstructions.trim());

    if (index != -1) {
      final existing = state[index];
      final updated = existing.copyWith(
        quantity: existing.quantity + quantity,
      );
      final newList = List<FoodCartItem>.from(state);
      newList[index] = updated;
      state = newList;
    } else {
      state = [
        ...state,
        FoodCartItem(
          item: item,
          quantity: quantity,
          selectedExtras: selectedExtras,
          specialInstructions: specialInstructions,
        ),
      ];
    }
  }

  void updateQuantity(String itemId, int newQuantity, {String? cartId}) {
    if (newQuantity <= 0) {
      removeFromCart(itemId, cartId: cartId);
      return;
    }
    state = [
      for (final cartItem in state)
        if (cartId != null
            ? cartItem.cartId == cartId
            : cartItem.item.id == itemId)
          cartItem.copyWith(quantity: newQuantity)
        else
          cartItem,
    ];
  }

  void removeFromCart(String itemId, {String? cartId}) {
    state = state
        .where((c) => cartId != null ? c.cartId != cartId : c.item.id != itemId)
        .toList();
  }

  void clearCart() {
    state = [];
  }

  int get subtotal {
    return state.fold<int>(0, (sum, item) => sum + item.totalPerItem);
  }

  int get totalItemsCount {
    return state.fold<int>(0, (sum, item) => sum + item.quantity);
  }

  String generateWhatsAppMessage({
    required String studentName,
    required String lodgeDeliveryAddress,
    required String studentPhone,
  }) {
    if (state.isEmpty) return '';

    final buffer = StringBuffer();
    buffer.writeln('🍱 *NEW PLAZA CAMPUS FOOD ORDER* 🚀');
    buffer.writeln('━━━━━━━━━━━━━━━━━━━━');
    buffer.writeln('👤 *Customer:* $studentName');
    buffer.writeln('📍 *Delivery Lodge:* $lodgeDeliveryAddress');
    buffer.writeln('📞 *Phone:* $studentPhone');
    buffer.writeln('━━━━━━━━━━━━━━━━━━━━');
    buffer.writeln('*ORDER ITEMS:*');

    for (var i = 0; i < state.length; i++) {
      final c = state[i];
      buffer.writeln('${i + 1}. *${c.quantity}x ${c.item.name}* - ${PlazaCurrency.format(c.totalPerItem)}');
      if (c.selectedExtras.isNotEmpty) {
        final extrasStr = c.selectedExtras.map((e) => '+ ${e.name} (${PlazaCurrency.format(e.price)})').join(', ');
        buffer.writeln('   _Extras: $extrasStr');
      }
      if (c.specialInstructions.isNotEmpty) {
        buffer.writeln('   _Note: ${c.specialInstructions}_');
      }
    }

    const deliveryFee = 300;
    final total = subtotal + deliveryFee;

    buffer.writeln('━━━━━━━━━━━━━━━━━━━━');
    buffer.writeln('🍲 *Subtotal:* ${PlazaCurrency.format(subtotal)}');
    buffer.writeln('🛵 *Lodge Delivery:* ${PlazaCurrency.format(deliveryFee)}');
    buffer.writeln('💰 *TOTAL AMOUNT:* ${PlazaCurrency.format(total)}');
    buffer.writeln('━━━━━━━━━━━━━━━━━━━━');
    buffer.writeln('Please confirm order preparation and send account details for payment. Thank you! 🙏');

    return buffer.toString();
  }
}

final foodCartProvider =
    StateNotifierProvider<FoodCartNotifier, List<FoodCartItem>>((ref) {
  return FoodCartNotifier();
});

final foodCartSubtotalProvider = Provider<int>((ref) {
  final cart = ref.watch(foodCartProvider);
  return cart.fold<int>(0, (sum, item) => sum + item.totalPerItem);
});

final foodCartTotalItemsProvider = Provider<int>((ref) {
  final cart = ref.watch(foodCartProvider);
  return cart.fold<int>(0, (sum, item) => sum + item.quantity);
});
