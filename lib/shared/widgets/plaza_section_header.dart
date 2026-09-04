import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

/// Plaza Design System — Section Header
/// Standard title row used by every screen section: bold title,
/// optional trailing action ("See all"), and the same bottom gap.
class PlazaSectionHeader extends StatelessWidget {
  const PlazaSectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.large = false,
    this.padding = const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      0,
      AppSpacing.lg,
      AppSpacing.md,
    ),
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Large variant for detail screens; compact for feed sections.
  final bool large;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: large ? AppTypography.titleLarge : AppTypography.titleMedium,
            ),
          ),
          if (actionLabel != null && onAction != null)
            GestureDetector(
              onTap: onAction,
              child: Text(
                actionLabel!,
                style: AppTypography.labelLarge.copyWith(
                  color: Theme.of(context).colorScheme.secondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
