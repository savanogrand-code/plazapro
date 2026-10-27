import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_colors.dart';
import 'package:plaza/core/utils/currency_helper.dart';
import 'package:plaza/shared/widgets/plaza_image.dart';
import '../models/food_model.dart';
import '../providers/food_provider.dart';

class FoodCustomizerDialog extends ConsumerStatefulWidget {
  final FoodItem item;

  const FoodCustomizerDialog({super.key, required this.item});

  static Future<void> show(BuildContext context, FoodItem item) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => FoodCustomizerDialog(item: item),
    );
  }

  @override
  ConsumerState<FoodCustomizerDialog> createState() => _FoodCustomizerDialogState();
}

class _FoodCustomizerDialogState extends ConsumerState<FoodCustomizerDialog> {
  int _quantity = 1;
  final List<FoodExtraOption> _selectedExtras = [];
  final _notesController = TextEditingController();

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  int get _totalPrice {
    final extrasSum = _selectedExtras.fold<int>(0, (sum, e) => sum + e.price);
    return (widget.item.price + extrasSum) * _quantity;
  }

  void _toggleExtra(FoodExtraOption extra) {
    setState(() {
      if (_selectedExtras.contains(extra)) {
        _selectedExtras.remove(extra);
      } else {
        _selectedExtras.add(extra);
      }
    });
    HapticFeedback.lightImpact();
  }

  void _addToCart() {
    final existingCart = ref.read(foodCartProvider);
    if (existingCart.isNotEmpty && existingCart.first.item.kitchenId != widget.item.kitchenId) {
      final existingKitchenName = existingCart.first.item.kitchenName;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Different Kitchen', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          content: Text(
            'Your cart currently contains meals from "$existingKitchenName". Would you like to clear your cart and start an order from "${widget.item.kitchenName}"?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Keep Existing Cart'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                ref.read(foodCartProvider.notifier).clearCart();
                _doAddToCart();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: context.plaza.accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Clear & Start New Order'),
            ),
          ],
        ),
      );
      return;
    }

    _doAddToCart();
  }

  void _doAddToCart() {
    HapticFeedback.mediumImpact();
    ref.read(foodCartProvider.notifier).addToCart(
          item: widget.item,
          quantity: _quantity,
          selectedExtras: _selectedExtras,
          specialInstructions: _notesController.text.trim(),
        );

    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Added ${_quantity}x ${widget.item.name} to cart'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(20),
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Item Banner & Details
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    width: 80,
                    height: 80,
                    child: PlazaImage(
                      imageUrl: widget.item.photoUrl,
                      fit: BoxFit.cover,
                      category: PlazaImageCategory.food,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.item.name,
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'by ${widget.item.kitchenName}',
                        style: TextStyle(
                          color: plaza.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        PlazaCurrency.format(widget.item.price),
                        style: TextStyle(
                          color: plaza.accent,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              widget.item.description,
              style: TextStyle(color: plaza.textSecondary, fontSize: 13, height: 1.3),
            ),
            const SizedBox(height: 20),

            // ── Extras & Add-ons (Proteins, Sides) ──
            if (widget.item.extraOptions.isNotEmpty) ...[
              const Text(
                'Add Extras & Options',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
              ),
              const SizedBox(height: 8),
              ...widget.item.extraOptions.map((extra) {
                final isSelected = _selectedExtras.contains(extra);
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? plaza.accent.withValues(alpha: 0.1)
                        : (isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.03)),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isSelected ? plaza.accent : (isDark ? Colors.white10 : Colors.black12),
                    ),
                  ),
                  child: ListTile(
                    onTap: () => _toggleExtra(extra),
                    title: Text(extra.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '+${PlazaCurrency.format(extra.price)}',
                          style: TextStyle(
                            color: plaza.accent,
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          isSelected ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                          color: isSelected ? plaza.accent : Colors.grey,
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 16),
            ],

            // ── Special Instructions / Notes ──
            const Text(
              'Special Chef Notes / Instructions (Optional)',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _notesController,
              decoration: const InputDecoration(
                hintText: 'e.g. Extra pepper, separate soup, warm delivery',
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
            ),
            const SizedBox(height: 20),

            // ── Quantity Selector & Add Button ──
            Row(
              children: [
                // Quantity Buttons
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove_rounded, size: 18),
                        onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
                      ),
                      Text(
                        '$_quantity',
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_rounded, size: 18),
                        onPressed: () => setState(() => _quantity++),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),

                // Add to Cart Button
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _addToCart,
                    icon: const Icon(Icons.shopping_bag_outlined, size: 18),
                    label: Text(
                      'Add • ${PlazaCurrency.format(_totalPrice)}',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: plaza.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }
}
