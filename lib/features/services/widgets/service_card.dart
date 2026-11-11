import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_shadows.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../shared/widgets/plaza_image.dart';
import '../../../shared/widgets/plaza_avatar.dart';
import '../../../shared/widgets/keep_alive_wrapper.dart';
import '../models/service_model.dart';

class ServiceCard extends StatelessWidget {
  final CampusService service;

  const ServiceCard({super.key, required this.service});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final cardBg = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final borderColor = isDark ? CampusColors.borderDark : CampusColors.border;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    final bannerPhoto = service.portfolioPhotos.isNotEmpty
        ? service.portfolioPhotos.first
        : 'https://images.unsplash.com/photo-1521737604893-d14cc237f11d?w=800';

    return KeepAliveWrapper(
      child: Container(
      margin: const EdgeInsets.only(bottom: CampusSpacing.lg),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(CampusRadius.xl),
        border: Border.all(color: borderColor),
        boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          context.push('/service/${service.id}', extra: service);
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Portfolio Cover Banner ──
            Stack(
              children: [
                PlazaImage(
                  imageUrl: bannerPhoto,
                  height: 140,
                  width: double.infinity,
                  category: PlazaImageCategory.service,
                  fallbackLabel: service.title,
                ),
                // Gradient overlay
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.7),
                        ],
                      ),
                    ),
                  ),
                ),
                // Category Chip (Top Left)
                Positioned(
                  top: CampusSpacing.md,
                  left: CampusSpacing.md,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md, vertical: CampusSpacing.xs),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(CampusRadius.full),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(service.category.icon, size: 13, color: Colors.white),
                        const SizedBox(width: 4),
                        Text(
                          service.category.displayName,
                          style: CampusTextStyles.labelSM(color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
                // Rating Badge (Top Right)
                Positioned(
                  top: CampusSpacing.md,
                  right: CampusSpacing.md,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.sm, vertical: CampusSpacing.xs),
                    decoration: BoxDecoration(
                      color: CampusColors.amber,
                      borderRadius: BorderRadius.circular(CampusRadius.sm),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (service.reviewCount > 0) ...[
                          const Icon(Icons.star_rounded, size: 14, color: Colors.white),
                          const SizedBox(width: 2),
                          Text(
                            '${service.rating.toStringAsFixed(1)} (${service.reviewCount})',
                            style: CampusTextStyles.labelSM(color: Colors.white),
                          ),
                        ] else ...[
                          Text(
                            'New Provider',
                            style: CampusTextStyles.labelSM(color: Colors.white),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                // Delivery Type Pill (Bottom Left)
                Positioned(
                  bottom: CampusSpacing.sm,
                  left: CampusSpacing.md,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.sm, vertical: 3),
                    decoration: BoxDecoration(
                      color: CampusColors.amber.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(CampusRadius.sm),
                    ),
                    child: Text(
                      service.deliveryTypeLabel,
                      style: CampusTextStyles.labelSM(color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),

            // ── Service Details & Provider Info ──
            Padding(
              padding: const EdgeInsets.all(CampusSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      PlazaAvatar(
                        avatarUrl: service.providerAvatar,
                        name: service.providerName,
                        radius: 14,
                        isVerified: service.isProviderVerified,
                      ),
                      const SizedBox(width: CampusSpacing.sm),
                      Expanded(
                        child: Text(
                          service.providerName,
                          style: CampusTextStyles.labelMD(color: textSecondary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (service.isProviderVerified)
                        const Icon(Icons.verified_rounded, size: 14, color: CampusColors.amber),
                    ],
                  ),
                  const SizedBox(height: CampusSpacing.sm),

                  Text(
                    service.title,
                    style: CampusTextStyles.headingSM(color: textPrimary),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: CampusSpacing.xs),

                  Text(
                    service.location,
                    style: CampusTextStyles.bodySM(color: textSecondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: CampusSpacing.md),

                  // Price Row & View Action
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Starting from',
                            style: CampusTextStyles.labelSM(color: textSecondary),
                          ),
                          Text(
                            PlazaCurrency.format(service.startingPrice),
                            style: CampusTextStyles.price(color: CampusColors.amber),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md, vertical: CampusSpacing.sm),
                        decoration: BoxDecoration(
                          color: CampusColors.amber.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(CampusRadius.md),
                        ),
                        child: Row(
                          children: [
                            Text(
                              'Book / View',
                              style: CampusTextStyles.labelMD(color: CampusColors.amber),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.arrow_forward_ios_rounded, size: 11, color: CampusColors.amber),
                          ],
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
