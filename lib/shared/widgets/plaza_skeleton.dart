import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';

/// Plaza Design System — Skeleton Loader
/// Standard shimmer/pulse placeholder used while feeds and details load.
/// One look everywhere, in both themes.
class PlazaSkeleton extends StatefulWidget {
  const PlazaSkeleton({
    super.key,
    this.width,
    this.height = 16,
    this.radius,
  });

  final double? width;
  final double height;
  final double? radius;

  @override
  State<PlazaSkeleton> createState() => _PlazaSkeletonState();
}

class _PlazaSkeletonState extends State<PlazaSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _animation = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = context.plaza.surfaceAltColor;
    return FadeTransition(
      opacity: _animation.drive(Tween(begin: 0.4, end: 1.0)),
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: base,
          borderRadius: BorderRadius.circular(widget.radius ?? AppSpacing.radiusSm),
        ),
      ),
    );
  }
}

/// Plaza Design System — Skeleton List Card
/// Standard placeholder for feed cards while loading.
class PlazaSkeletonCard extends StatelessWidget {
  const PlazaSkeletonCard({super.key, this.imageHeight = 200});

  final double imageHeight;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.plaza.surfaceColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: context.plaza.borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PlazaSkeleton(width: double.infinity, height: imageHeight, radius: 0),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PlazaSkeleton(width: 160, height: 16),
                const SizedBox(height: AppSpacing.sm),
                PlazaSkeleton(width: 220, height: 12),
                const SizedBox(height: AppSpacing.md),
                PlazaSkeleton(width: 100, height: 14),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Haptic helper so all screens share one impact convention.
class PlazaHaptics {
  PlazaHaptics._();

  static void light() => HapticFeedback.lightImpact();
  static void selection() => HapticFeedback.selectionClick();
  static void success() => HapticFeedback.mediumImpact();
}
