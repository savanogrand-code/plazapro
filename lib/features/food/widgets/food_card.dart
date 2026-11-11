import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_shadows.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../shared/widgets/plaza_image.dart';
import '../../../shared/widgets/keep_alive_wrapper.dart';
import '../models/food_model.dart';

class FoodCard extends StatelessWidget {
  final FoodItem item;
  final VoidCallback onTap;
  final VoidCallback onAddToCart;

  const FoodCard({
    super.key,
    required this.item,
    required this.onTap,
    required this.onAddToCart,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final cardBg = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final borderColor = isDark ? CampusColors.borderDark : CampusColors.border;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return KeepAliveWrapper(
      child: Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(CampusRadius.lg),
        border: Border.all(color: borderColor),
        boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image with Prep Time & Category Tag
            Stack(
              children: [
                PlazaImage(
                  imageUrl: item.photoUrl,
                  height: 120,
                  width: double.infinity,
                  category: PlazaImageCategory.food,
                  fallbackLabel: item.name,
                  heroTag: 'food-img-${item.id}',
                ),
                Positioned(
                  top: CampusSpacing.sm,
                  left: CampusSpacing.sm,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.sm, vertical: CampusSpacing.xs),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(CampusRadius.sm),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.timer_outlined, color: Colors.white, size: 12),
                        const SizedBox(width: 4),
                        Text(
                          item.prepTime,
                          style: CampusTextStyles.labelSM(color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
                if (!item.isAvailable)
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.65),
                      child: Center(
                        child: Text(
                          'Sold Out',
                          style: CampusTextStyles.labelMD(color: Colors.white),
                        ),
                      ),
                    ),
                  ),
              ],
            ),

            // Food Details
            Padding(
              padding: const EdgeInsets.all(CampusSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    style: CampusTextStyles.headingSM(color: textPrimary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.kitchenName,
                    style: CampusTextStyles.labelSM(color: textSecondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: CampusSpacing.sm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        PlazaCurrency.format(item.price),
                        style: CampusTextStyles.price(color: CampusColors.amber),
                      ),
                      InkWell(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          onAddToCart();
                        },
                        borderRadius: BorderRadius.circular(CampusRadius.sm),
                        child: Container(
                          padding: const EdgeInsets.all(CampusSpacing.xs + 2),
                          decoration: BoxDecoration(
                            color: CampusColors.amber.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(CampusRadius.sm),
                          ),
                          child: const Icon(Icons.add_rounded, size: 18, color: CampusColors.amber),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
}
