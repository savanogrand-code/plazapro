import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Plaza Design System — Unified Card Container
/// Standard chrome for every card in the app: soft shadow, 24px radius,
/// subtle border. Replaces per-screen hand-built BoxDecoration blocks.
class PlazaCard extends StatelessWidget {
  const PlazaCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
    this.radius,
    this.borderColor,
    this.color,
    this.clipBehavior = Clip.antiAlias,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;
  final double? radius;
  final Color? borderColor;
  final Color? color;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final r = radius ?? 24;

    final card = Container(
      decoration: BoxDecoration(
        color: color ?? (isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white),
        borderRadius: BorderRadius.circular(r),
        border: Border.all(
          color: borderColor ??
              (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: AppColors.lightShadow,
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      clipBehavior: clipBehavior,
      child: padding == null ? child : Padding(padding: padding!, child: child),
    );

    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(r),
        child: card,
      ),
    );
  }
}
