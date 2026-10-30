import 'package:flutter/material.dart';
import '../../core/theme/campus_colors.dart';
import '../../core/theme/campus_shadows.dart';
import '../../core/theme/campus_spacing.dart';

/// Campus UI — Base Card Component
///
/// Wrap any content in a warm surface card with optional amber accent border.
class CampusCard extends StatelessWidget {
  const CampusCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.accentTop = false,
    this.margin = EdgeInsets.zero,
    this.elevated = false,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  /// Show a 3px amber top border accent
  final bool accentTop;
  final EdgeInsetsGeometry margin;

  /// Use stronger shadow elevation
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color cardBg = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final Color borderColor = isDark ? CampusColors.borderDark : CampusColors.border;

    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(CampusRadius.lg),
          border: Border(
            top: accentTop
                ? const BorderSide(color: CampusColors.amber, width: 3)
                : BorderSide(color: borderColor, width: 1),
            left: BorderSide(color: borderColor, width: 1),
            right: BorderSide(color: borderColor, width: 1),
            bottom: BorderSide(color: borderColor, width: 1),
          ),
          boxShadow: elevated
              ? (isDark ? CampusShadows.cardDark : CampusShadows.card)
              : (isDark ? [] : CampusShadows.cardLight),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(CampusRadius.lg),
          child: onTap != null
              ? Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onTap,
                    child: padding != null
                        ? Padding(padding: padding!, child: child)
                        : child,
                  ),
                )
              : (padding != null
                  ? Padding(padding: padding!, child: child)
                  : child),
        ),
      ),
    );
  }
}
