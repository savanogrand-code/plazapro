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
/// Standard placeholder for marketplace and general feed cards while loading.
class PlazaSkeletonCard extends StatelessWidget {
  const PlazaSkeletonCard({super.key, this.imageHeight = 200});

  final double imageHeight;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.plaza.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.plaza.borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PlazaSkeleton(width: double.infinity, height: imageHeight, radius: 0),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PlazaSkeleton(width: 140, height: 16),
                const SizedBox(height: AppSpacing.sm),
                PlazaSkeleton(width: 180, height: 12),
                const SizedBox(height: AppSpacing.md),
                PlazaSkeleton(width: 90, height: 14),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Plaza Design System — Skeleton Event Card
/// Placeholder for events feed while loading.
class PlazaEventSkeletonCard extends StatelessWidget {
  const PlazaEventSkeletonCard({super.key});

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: plaza.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: plaza.borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PlazaSkeleton(width: double.infinity, height: 160, radius: 0),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: const [
                    PlazaSkeleton(width: 180, height: 18),
                    PlazaSkeleton(width: 60, height: 20, radius: 10),
                  ],
                ),
                const SizedBox(height: 10),
                const PlazaSkeleton(width: 140, height: 12),
                const SizedBox(height: 14),
                Row(
                  children: const [
                    PlazaSkeleton(width: 24, height: 24, radius: 12),
                    SizedBox(width: 8),
                    PlazaSkeleton(width: 110, height: 12),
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

/// Plaza Design System — Skeleton Housing Card
/// Placeholder for housing feed while loading.
class PlazaHousingSkeletonCard extends StatelessWidget {
  const PlazaHousingSkeletonCard({super.key});

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        color: plaza.surfaceColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: plaza.borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PlazaSkeleton(width: double.infinity, height: 220, radius: 0),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: const [
                    PlazaSkeleton(width: 190, height: 18),
                    PlazaSkeleton(width: 50, height: 18, radius: 8),
                  ],
                ),
                const SizedBox(height: 8),
                const PlazaSkeleton(width: 130, height: 13),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: const [
                    PlazaSkeleton(width: 100, height: 18),
                    PlazaSkeleton(width: 80, height: 14),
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

/// Plaza Design System — Skeleton Academic Material Row
/// Placeholder for study handouts / past questions while loading.
class PlazaAcademicSkeletonRow extends StatelessWidget {
  const PlazaAcademicSkeletonRow({super.key});

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: plaza.surfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: plaza.borderColor),
      ),
      child: Row(
        children: [
          const PlazaSkeleton(width: 36, height: 36, radius: 8),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                PlazaSkeleton(width: 90, height: 14),
                SizedBox(height: 6),
                PlazaSkeleton(width: 170, height: 11),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const PlazaSkeleton(width: 20, height: 20, radius: 10),
        ],
      ),
    );
  }
}

/// Plaza Design System — Skeleton Roommate Card
/// Placeholder for roommate requests while loading.
class PlazaRoommateSkeletonCard extends StatelessWidget {
  const PlazaRoommateSkeletonCard({super.key});

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: plaza.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: plaza.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const PlazaSkeleton(width: 48, height: 48, radius: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    PlazaSkeleton(width: 130, height: 16),
                    SizedBox(height: 6),
                    PlazaSkeleton(width: 180, height: 12),
                  ],
                ),
              ),
              const PlazaSkeleton(width: 60, height: 24, radius: 12),
            ],
          ),
          const SizedBox(height: 16),
          const PlazaSkeleton(width: double.infinity, height: 14),
          const SizedBox(height: 8),
          const PlazaSkeleton(width: 200, height: 14),
          const SizedBox(height: 16),
          Row(
            children: const [
              PlazaSkeleton(width: 80, height: 28, radius: 14),
              SizedBox(width: 8),
              PlazaSkeleton(width: 90, height: 28, radius: 14),
              Spacer(),
              PlazaSkeleton(width: 70, height: 28, radius: 14),
            ],
          ),
        ],
      ),
    );
  }
}

/// Plaza Design System — Skeleton Notification Row
/// Clean placeholder row for notification activity feed while loading.
class PlazaNotificationSkeletonRow extends StatelessWidget {
  const PlazaNotificationSkeletonRow({super.key});

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: plaza.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: plaza.borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PlazaSkeleton(width: 42, height: 42, radius: 21),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                PlazaSkeleton(width: 160, height: 14),
                SizedBox(height: 6),
                PlazaSkeleton(width: double.infinity, height: 12),
                SizedBox(height: 6),
                PlazaSkeleton(width: 80, height: 10),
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
