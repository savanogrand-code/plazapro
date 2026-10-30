import 'package:flutter/material.dart';
import '../../core/theme/campus_colors.dart';
import '../../core/theme/campus_spacing.dart';

/// Campus UI — Shimmer Skeleton Loading Placeholder
///
/// Usage:
/// ```dart
/// CampusSkeleton(height: 200, width: double.infinity)
/// CampusSkeleton.circle(size: 48)
/// CampusSkeleton.text(width: 120)
/// ```
class CampusSkeleton extends StatefulWidget {
  const CampusSkeleton({
    super.key,
    this.height,
    this.width,
    this.borderRadius,
  });

  const CampusSkeleton.circle({super.key, required double size})
      : height = size,
        width = size,
        borderRadius = size / 2;

  const CampusSkeleton.text({super.key, this.width})
      : height = 14,
        borderRadius = 7;

  final double? height;
  final double? width;
  final double? borderRadius;

  @override
  State<CampusSkeleton> createState() => _CampusSkeletonState();
}

class _CampusSkeletonState extends State<CampusSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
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
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    final Color baseColor = isDark
        ? const Color(0xFF2A2520)
        : const Color(0xFFEDE5D8);
    final Color shimmerColor = isDark
        ? const Color(0xFF3A3028)
        : const Color(0xFFF5EFE6);

    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: Color.lerp(baseColor, shimmerColor, _animation.value),
          borderRadius: BorderRadius.circular(widget.borderRadius ?? CampusRadius.md),
        ),
      ),
    );
  }
}

/// Skeleton layout for a full listing card
class CampusListingCardSkeleton extends StatelessWidget {
  const CampusListingCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(CampusRadius.xl),
        color: isDark ? CampusColors.surfaceDark : CampusColors.surface,
        border: Border.all(
          color: isDark ? CampusColors.borderDark : CampusColors.border,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ClipRRect(
            borderRadius: BorderRadius.vertical(top: Radius.circular(CampusRadius.xl)),
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: CampusSkeleton(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CampusSkeleton(height: 16, width: double.infinity),
                const SizedBox(height: 8),
                Row(
                  children: const [
                    CampusSkeleton(height: 20, width: 80),
                    Spacer(),
                    CampusSkeleton(height: 12, width: 60),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
