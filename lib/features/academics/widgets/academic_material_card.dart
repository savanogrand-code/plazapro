import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_shadows.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import '../models/academic_material.dart';
import '../providers/academic_provider.dart';

class AcademicMaterialCard extends ConsumerWidget {
  final AcademicMaterial material;

  const AcademicMaterialCard({super.key, required this.material});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final cardBg = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final borderColor = isDark ? CampusColors.borderDark : CampusColors.border;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    final typeColor = _getColorForType(material.materialType);

    return Container(
      margin: const EdgeInsets.only(bottom: CampusSpacing.md),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(CampusRadius.lg),
        border: Border.all(color: borderColor),
        boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          context.push('/material/${material.id}', extra: material);
        },
        child: Padding(
          padding: const EdgeInsets.all(CampusSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Row: Course Code Tag, Material Type Pill, Format Chip
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: CampusSpacing.md,
                      vertical: CampusSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: typeColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(CampusRadius.sm),
                      border: Border.all(color: typeColor.withValues(alpha: 0.25)),
                    ),
                    child: Text(
                      material.courseCode,
                      style: CampusTextStyles.labelMD(color: typeColor),
                    ),
                  ),
                  const SizedBox(width: CampusSpacing.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: CampusSpacing.sm,
                      vertical: CampusSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(CampusRadius.sm),
                    ),
                    child: Text(
                      material.materialType.displayName,
                      style: CampusTextStyles.labelMD(color: textSecondary),
                    ),
                  ),
                  const Spacer(),
                  if (material.isVerified)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: CampusSpacing.sm,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: CampusColors.success.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(CampusRadius.sm),
                        border: Border.all(color: CampusColors.success.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.verified_rounded, size: 12, color: CampusColors.success),
                          const SizedBox(width: 3),
                          Text(
                            'Verified',
                            style: CampusTextStyles.labelSM(color: CampusColors.success),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: CampusSpacing.sm,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: CampusColors.amber.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(CampusRadius.sm),
                      ),
                      child: Text(
                        'Community',
                        style: CampusTextStyles.labelSM(color: CampusColors.amber),
                      ),
                    ),
                  const SizedBox(width: CampusSpacing.xs),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: CampusSpacing.sm,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: CampusColors.error.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(CampusRadius.sm),
                    ),
                    child: Text(
                      material.fileFormat,
                      style: CampusTextStyles.labelSM(color: CampusColors.error),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: CampusSpacing.md),

              // Course Title
              Text(
                material.courseTitle,
                style: CampusTextStyles.headingMD(color: textPrimary),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: CampusSpacing.xs),

              // Department, Level, and Session Year
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${material.department} • ${material.level}',
                      style: CampusTextStyles.bodySM(color: textSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    material.sessionYear,
                    style: CampusTextStyles.labelSM(color: textSecondary.withValues(alpha: 0.8)),
                  ),
                ],
              ),
              const SizedBox(height: CampusSpacing.md),

              // Footer: Downloads, Upvotes, and Uploader
              Row(
                children: [
                  Icon(Icons.download_rounded, size: 14, color: textSecondary),
                  const SizedBox(width: CampusSpacing.xs),
                  Text(
                    '${material.downloadCount}',
                    style: CampusTextStyles.labelSM(color: textSecondary),
                  ),
                  const SizedBox(width: CampusSpacing.md),
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(upvoteMaterialControllerProvider.notifier).upvote(material.id);
                    },
                    child: Row(
                      children: [
                        const Icon(Icons.thumb_up_alt_rounded, size: 14, color: CampusColors.success),
                        const SizedBox(width: 4),
                        Text(
                          '${material.upvoteCount} helpful',
                          style: CampusTextStyles.labelSM(color: CampusColors.success),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Text(
                    material.fileSize,
                    style: CampusTextStyles.labelSM(color: textSecondary),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getColorForType(StudyMaterialType type) {
    switch (type) {
      case StudyMaterialType.pastQuestion:
        return CampusColors.amber;
      case StudyMaterialType.summary:
        return const Color(0xFFEA580C); // Warm terracotta
      case StudyMaterialType.handout:
        return const Color(0xFF0284C7); // Academic blue
      case StudyMaterialType.textbook:
        return CampusColors.success;
    }
  }
}
