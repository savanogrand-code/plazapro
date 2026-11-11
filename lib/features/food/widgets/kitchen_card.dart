import 'package:flutter/material.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_shadows.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import '../../../shared/widgets/plaza_image.dart';
import '../../../shared/widgets/keep_alive_wrapper.dart';
import '../models/food_model.dart';

class KitchenCard extends StatelessWidget {
  final KitchenChef chef;
  final VoidCallback onTap;

  const KitchenCard({
    super.key,
    required this.chef,
    required this.onTap,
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
      width: 170,
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(CampusRadius.xl),
        border: Border.all(color: borderColor),
        boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Chef Image with Rating Badge
            Stack(
              children: [
                PlazaImage(
                  imageUrl: chef.avatarUrl,
                  height: 96,
                  width: double.infinity,
                  category: PlazaImageCategory.food,
                  fallbackLabel: chef.name,
                ),
                Positioned(
                  top: CampusSpacing.xs + 2,
                  right: CampusSpacing.xs + 2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.xs + 2, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(CampusRadius.sm),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (chef.reviewsCount > 0) ...[
                          const Icon(Icons.star_rounded, color: CampusColors.amber, size: 12),
                          const SizedBox(width: 2),
                          Text(
                            chef.rating.toStringAsFixed(1),
                            style: CampusTextStyles.labelSM(color: Colors.white),
                          ),
                        ] else ...[
                          Text(
                            'NEW',
                            style: CampusTextStyles.labelSM(color: CampusColors.amber),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (!chef.isOpenNow)
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.65),
                      child: Center(
                        child: Text(
                          'Closed',
                          style: CampusTextStyles.labelMD(color: Colors.white),
                        ),
                      ),
                    ),
                  ),
              ],
            ),

            // Chef Details
            Padding(
              padding: const EdgeInsets.all(CampusSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    chef.name,
                    style: CampusTextStyles.headingSM(color: textPrimary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    chef.specialty,
                    style: CampusTextStyles.labelSM(color: textSecondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: CampusSpacing.xs),
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: chef.isOpenNow ? CampusColors.success : CampusColors.error,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        chef.isOpenNow ? 'Open Now' : 'Closed',
                        style: CampusTextStyles.labelSM(
                          color: chef.isOpenNow ? CampusColors.success : CampusColors.error,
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
