import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

/// Plaza Design System — Unified Button
/// One button component for the whole app. Replaces hand-built
/// InkWells/Containers styled as buttons across screens.
enum PlazaButtonVariant { primary, secondary, ghost, danger }

class PlazaButton extends StatelessWidget {
  const PlazaButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = PlazaButtonVariant.primary,
    this.icon,
    this.loading = false,
    this.expanded = true,
    this.padding,
  });

  final String label;
  final VoidCallback? onPressed;
  final PlazaButtonVariant variant;
  final IconData? icon;
  final bool loading;
  final bool expanded;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final disabled = onPressed == null || loading;

    final Color bg;
    final Color fg;
    final BorderSide side;
    switch (variant) {
      case PlazaButtonVariant.primary:
        // Plaza convention: accent-colored call-to-action.
        bg = colorScheme.secondary;
        fg = colorScheme.onSecondary;
        side = BorderSide.none;
      case PlazaButtonVariant.secondary:
        bg = Colors.transparent;
        fg = colorScheme.secondary;
        side = BorderSide(color: colorScheme.secondary);
      case PlazaButtonVariant.ghost:
        bg = Colors.transparent;
        fg = colorScheme.secondary;
        side = BorderSide.none;
      case PlazaButtonVariant.danger:
        bg = colorScheme.error;
        fg = Colors.white;
        side = BorderSide.none;
    }

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          )
        else if (icon != null) ...[
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: AppSpacing.sm),
        ],
        Text(
          label,
          style: AppTypography.labelLarge.copyWith(color: fg),
        ),
      ],
    );

    return Opacity(
      opacity: disabled && !loading ? 0.45 : 1.0,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: AppSpacing.borderRadiusMd,
          side: side,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: disabled
              ? null
              : () {
                  HapticFeedback.lightImpact();
                  onPressed!();
                },
          child: Container(
            padding: padding ??
                const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xxl,
                  vertical: AppSpacing.lg,
                ),
            alignment: expanded ? Alignment.center : null,
            child: content,
          ),
        ),
      ),
    );
  }
}
