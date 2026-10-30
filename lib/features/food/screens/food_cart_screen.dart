import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/theme/app_colors.dart';
import 'package:plaza/core/utils/currency_helper.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/food_model.dart';
import '../providers/food_provider.dart';

class FoodCartScreen extends ConsumerStatefulWidget {
  const FoodCartScreen({super.key});

  @override
  ConsumerState<FoodCartScreen> createState() => _FoodCartScreenState();
}

class _FoodCartScreenState extends ConsumerState<FoodCartScreen> {
  final _lodgeController = TextEditingController();
  final _phoneController = TextEditingController();
  static const int _lodgeDeliveryFee = 300;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(userProfileProvider).value;
    if (profile?.phoneNumber != null) {
      _phoneController.text = profile!.phoneNumber!;
    }
  }

  @override
  void dispose() {
    _lodgeController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _placeOrderViaWhatsApp(List<FoodCartItem> cartItems, int subtotal) async {
    final lodgeAddress = _lodgeController.text.trim();
    final phone = _phoneController.text.trim();

    if (lodgeAddress.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your lodge delivery address & room number')),
      );
      return;
    }

    final profile = ref.read(userProfileProvider).value;
    final studentName = profile?.fullName ?? 'FULAFIA Student';

    final orderMessage = ref.read(foodCartProvider.notifier).generateWhatsAppMessage(
          studentName: studentName,
          lodgeDeliveryAddress: lodgeAddress,
          studentPhone: phone.isNotEmpty ? phone : 'Not specified',
        );
    String targetPhone = '2348139402911'; // Campus food dispatcher default
    if (cartItems.isNotEmpty) {
      final kitchenId = cartItems.first.item.kitchenId;
      final chefs = ref.read(chefsFeedProvider).value ?? [];
      try {
        final matchedChef = chefs.firstWhere((c) => c.id == kitchenId);
        if (matchedChef.whatsappNumber.isNotEmpty) {
          String cleaned = matchedChef.whatsappNumber.replaceAll(RegExp(r'[^0-9]'), '');
          if (cleaned.startsWith('0')) cleaned = '234${cleaned.substring(1)}';
          targetPhone = cleaned;
        }
      } catch (_) {}
    }

    final text = Uri.encodeComponent(orderMessage);

    final uri = Uri.parse('https://wa.me/$targetPhone?text=$text');

    HapticFeedback.mediumImpact();
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (mounted) {
        _showOrderConfirmedDialog();
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open WhatsApp. Please check your app.')),
        );
      }
    }
  }

  void _showOrderConfirmedDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.green, size: 28),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Order Dispatched',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
              ),
            ),
          ],
        ),
        content: const Text(
          'Your food order details have been sent directly to the campus chef on WhatsApp. They will confirm and deliver to your lodge shortly.',
          style: TextStyle(fontSize: 14, height: 1.4),
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              ref.read(foodCartProvider.notifier).clearCart();
              Navigator.pop(context);
              context.pop();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Back to Food Hub', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cartItems = ref.watch(foodCartProvider);
    final subtotal = ref.watch(foodCartSubtotalProvider);

    if (cartItems.isEmpty) {
      return Scaffold(
        backgroundColor: plaza.bg,
        appBar: AppBar(
          backgroundColor: plaza.bg,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            onPressed: () => context.canPop() ? context.pop() : context.go('/food'),
          ),
          title: const Text('Food Cart', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.remove_shopping_cart_outlined, size: 80, color: plaza.textSecondary.withValues(alpha: 0.5)),
              const SizedBox(height: 16),
              const Text('Your cart is empty', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
              const SizedBox(height: 6),
              Text(
                'Explore student kitchens and add delicious meals!',
                style: TextStyle(color: plaza.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () => context.canPop() ? context.pop() : context.go('/food'),
                icon: const Icon(Icons.restaurant_menu_rounded, size: 18),
                label: const Text('Browse Campus Meals', style: TextStyle(fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: plaza.accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.canPop() ? context.pop() : context.go('/food'),
        ),
        title: const Text('Order Checkout', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        actions: [
          TextButton(
            onPressed: () {
              HapticFeedback.lightImpact();
              ref.read(foodCartProvider.notifier).clearCart();
            },
            child: const Text('Clear', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          // ── Cart Items List ──
          ...cartItems.map((cartItem) {
            final item = cartItem.item;
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'by ${item.kitchenName}',
                          style: TextStyle(color: plaza.textSecondary, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                        if (cartItem.selectedExtras.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            cartItem.selectedExtras.map((e) => '+ ${e.name}').join(', '),
                            style: TextStyle(color: plaza.accent, fontSize: 11, fontWeight: FontWeight.w600),
                          ),
                        ],
                        if (cartItem.specialInstructions.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Note: ${cartItem.specialInstructions}',
                            style: TextStyle(color: plaza.textSecondary, fontSize: 11, fontStyle: FontStyle.italic),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          PlazaCurrency.format(cartItem.totalPerItem),
                          style: TextStyle(color: plaza.accent, fontWeight: FontWeight.w900, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline_rounded, size: 20),
                        onPressed: () => ref
                            .read(foodCartProvider.notifier)
                            .updateQuantity(item.id, cartItem.quantity - 1, cartId: cartItem.cartId),
                      ),
                      Text('${cartItem.quantity}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
                        onPressed: () => ref
                            .read(foodCartProvider.notifier)
                            .updateQuantity(item.id, cartItem.quantity + 1, cartId: cartItem.cartId),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 16),

          // ── Lodge Delivery Details ──
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.location_on_rounded, color: plaza.accent, size: 20),
                    const SizedBox(width: 8),
                    const Text('Lodge Delivery Address', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _lodgeController,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Precious Lodge, Gate 2, Room B4',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    hintText: 'Phone number for delivery rider',
                    prefixIcon: Icon(Icons.phone_outlined, size: 18),
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // ── Cost Breakdown ──
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Food Subtotal', style: TextStyle(color: plaza.textSecondary, fontSize: 13)),
                    Text(PlazaCurrency.format(subtotal), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Lodge Delivery Fee', style: TextStyle(color: plaza.textSecondary, fontSize: 13)),
                    Text(PlazaCurrency.format(_lodgeDeliveryFee), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  ],
                ),
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total to Pay', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                    Text(
                      PlazaCurrency.format(subtotal + _lodgeDeliveryFee),
                      style: TextStyle(color: plaza.accent, fontWeight: FontWeight.w900, fontSize: 18),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // ── WhatsApp Order Placement Button ──
          ElevatedButton.icon(
            onPressed: () => _placeOrderViaWhatsApp(cartItems, subtotal),
            icon: const Icon(Icons.chat_bubble_rounded, size: 20),
            label: Text(
              'Send Order via WhatsApp • ${PlazaCurrency.format(subtotal + _lodgeDeliveryFee)}',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.whatsapp,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}
