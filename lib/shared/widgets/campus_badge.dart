import 'package:flutter/material.dart';
import '../../core/theme/campus_colors.dart';
import '../../core/theme/campus_typography.dart';
import '../../core/theme/campus_spacing.dart';

/// Badge variant
enum CampusBadgeVariant {
  verified,
  pending,
  sold,
  newListing,
  featured,
  sponsored,
  custom,
}

/// Campus UI — Badge / Label Component
///
/// Usage:
/// ```dart
/// CampusBadge.verified()
/// CampusBadge(label: 'New', variant: CampusBadgeVariant.newListing)
/// CampusBadge(label: 'Custom')
/// ```
class CampusBadge extends StatelessWidget {
  const CampusBadge({
    super.key,
    required this.label,
    this.variant = CampusBadgeVariant.custom,
    this.icon,
    this.color,
    this.backgroundColor,
  });

  const CampusBadge.verified({super.key})
      : label = 'Verified',
        variant = CampusBadgeVariant.verified,
        icon = null,
        color = null,
        backgroundColor = null;

  const CampusBadge.pending({super.key})
      : label = 'Pending',
        variant = CampusBadgeVariant.pending,
        icon = null,
        color = null,
        backgroundColor = null;

  const CampusBadge.sold({super.key})
      : label = 'Sold',
        variant = CampusBadgeVariant.sold,
        icon = null,
        color = null,
        backgroundColor = null;

  const CampusBadge.newListing({super.key})
      : label = 'New',
        variant = CampusBadgeVariant.newListing,
        icon = null,
        color = null,
        backgroundColor = null;

  const CampusBadge.featured({super.key})
      : label = 'Featured',
        variant = CampusBadgeVariant.featured,
        icon = null,
        color = null,
        backgroundColor = null;

  const CampusBadge.sponsored({super.key})
      : label = 'Sponsored',
        variant = CampusBadgeVariant.sponsored,
        icon = null,
        color = null,
        backgroundColor = null;

  final String label;
  final CampusBadgeVariant variant;
  final IconData? icon;

  /// Override colour for CampusBadgeVariant.custom
  final Color? color;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final _BadgeStyle style = _resolveStyle(variant, color, backgroundColor);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: style.bg,
        borderRadius: BorderRadius.circular(CampusRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (style.icon != null || icon != null) ...[
            Icon(icon ?? style.icon, size: 10, color: style.fg),
            const SizedBox(width: 3),
          ],
          Text(label, style: CampusTextStyles.labelMD(color: style.fg)),
        ],
      ),
    );
  }

  static _BadgeStyle _resolveStyle(
    CampusBadgeVariant variant,
    Color? customFg,
    Color? customBg,
  ) {
    return switch (variant) {
      CampusBadgeVariant.verified => const _BadgeStyle(
          bg: CampusColors.successBg,
          fg: CampusColors.success,
          icon: Icons.verified,
        ),
      CampusBadgeVariant.pending => const _BadgeStyle(
          bg: CampusColors.warningBg,
          fg: CampusColors.warning,
          icon: Icons.schedule,
        ),
      CampusBadgeVariant.sold => const _BadgeStyle(
          bg: Color(0xFFFEE2E2),
          fg: CampusColors.error,
        ),
      CampusBadgeVariant.newListing => const _BadgeStyle(
          bg: CampusColors.amberContainer,
          fg: CampusColors.amber,
          icon: Icons.fiber_new,
        ),
      CampusBadgeVariant.featured => const _BadgeStyle(
          bg: CampusColors.amberContainer,
          fg: CampusColors.amberBold,
          icon: Icons.star,
        ),
      CampusBadgeVariant.sponsored => const _BadgeStyle(
          bg: CampusColors.infoBg,
          fg: CampusColors.info,
        ),
      CampusBadgeVariant.custom => _BadgeStyle(
          bg: customBg ?? CampusColors.surfaceVariant,
          fg: customFg ?? CampusColors.textSecondary,
        ),
    };
  }
}

class _BadgeStyle {
  const _BadgeStyle({
    required this.bg,
    required this.fg,
    this.icon,
  });

  final Color bg;
  final Color fg;
  final IconData? icon;
}
