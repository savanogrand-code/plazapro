import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/app_theme.dart';

/// Plaza Design System — Status Badge
/// Single pill style for all badges on cards, detail screens, and lists.
enum PlazaBadgeStyle { neutral, accent, success, warning, error, info }

class PlazaBadge extends StatelessWidget {
  const PlazaBadge({
    super.key,
    required this.label,
    this.style = PlazaBadgeStyle.neutral,
    this.icon,
    this.onSurface = false,
  });

  final String label;
  final PlazaBadgeStyle style;
  final IconData? icon;

  /// True when the badge sits on top of an image (always solid, white text).
  final bool onSurface;

  Color get _solidColor => switch (style) {
        PlazaBadgeStyle.accent => AppColors.warning,
        PlazaBadgeStyle.success => AppColors.success,
        PlazaBadgeStyle.warning => AppColors.warning,
        PlazaBadgeStyle.error => AppColors.error,
        PlazaBadgeStyle.info => AppColors.info,
        PlazaBadgeStyle.neutral => AppColors.lightTextSecondary,
      };

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final plaza = context.plaza;

    final Color bg;
    final Color fg;
    if (onSurface) {
      bg = _solidColor;
      fg = Colors.white;
    } else {
      bg = switch (style) {
        PlazaBadgeStyle.accent => plaza.accentSoftColor,
        PlazaBadgeStyle.success => AppColors.success.withValues(alpha: 0.12),
        PlazaBadgeStyle.warning => AppColors.warning.withValues(alpha: 0.14),
        PlazaBadgeStyle.error => AppColors.error.withValues(alpha: 0.12),
        PlazaBadgeStyle.info => AppColors.info.withValues(alpha: 0.12),
        PlazaBadgeStyle.neutral => isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.grey.shade100,
      };
      fg = switch (style) {
        PlazaBadgeStyle.accent => plaza.accent,
        PlazaBadgeStyle.success => AppColors.success,
        PlazaBadgeStyle.warning => AppColors.warning,
        PlazaBadgeStyle.error => AppColors.error,
        PlazaBadgeStyle.info => AppColors.info,
        PlazaBadgeStyle.neutral =>
          isDark ? Colors.white70 : AppColors.lightTextSecondary,
      };
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, color: fg, size: 12),
            const SizedBox(width: AppSpacing.xs),
          ],
          Text(
            label,
            style: AppTypography.labelSmall.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
