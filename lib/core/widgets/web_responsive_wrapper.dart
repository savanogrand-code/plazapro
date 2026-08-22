import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Wraps the entire app in a max-width container on web/desktop.
/// On mobile, it renders the child as-is with no constraints.
///
/// On wide screens (>480px), the app is centered at 430px max width
/// with a branded gradient background filling the remaining space.
class WebResponsiveWrapper extends StatelessWidget {
  final Widget child;

  const WebResponsiveWrapper({super.key, required this.child});

  static const double _maxAppWidth = 430.0;

  @override
  Widget build(BuildContext context) {
    // On native mobile, skip the wrapper entirely
    if (!kIsWeb) return child;

    return LayoutBuilder(
      builder: (context, constraints) {
        // If the screen is narrow enough (phone browser), skip wrapper
        if (constraints.maxWidth <= _maxAppWidth + 20) {
          return child;
        }

        final isDark = Theme.of(context).brightness == Brightness.dark;

        return Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? [
                      const Color(0xFF0A0A12),
                      const Color(0xFF1A1520),
                      const Color(0xFF0D0D15),
                    ]
                  : [
                      const Color(0xFFF5F0E8),
                      const Color(0xFFE8DDD0),
                      const Color(0xFFF0EBE3),
                    ],
            ),
          ),
          child: Stack(
            children: [
              // Subtle branded side panels
              _buildSideBranding(context, constraints, isDark),

              // Centered app frame
              Center(
                child: Container(
                  width: _maxAppWidth,
                  height: double.infinity,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0C0B0A) : const Color(0xFFF7F5F0),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.15),
                        blurRadius: 40,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: child,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSideBranding(BuildContext context, BoxConstraints constraints, bool isDark) {
    final sideWidth = (constraints.maxWidth - _maxAppWidth) / 2;
    if (sideWidth < 80) return const SizedBox.shrink();

    return Positioned.fill(
      child: Row(
        children: [
          // Left branding
          SizedBox(
            width: sideWidth,
            child: _buildBrandPanel(isDark, isLeft: true),
          ),
          // Center gap (app area)
          SizedBox(width: _maxAppWidth),
          // Right branding
          SizedBox(
            width: sideWidth,
            child: _buildBrandPanel(isDark, isLeft: false),
          ),
        ],
      ),
    );
  }

  Widget _buildBrandPanel(bool isDark, {required bool isLeft}) {
    return Padding(
      padding: EdgeInsets.only(
        left: isLeft ? 40 : 20,
        right: isLeft ? 20 : 40,
        top: 60,
      ),
      child: Column(
        crossAxisAlignment: isLeft ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          // Official Logo Emblem
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.asset(
              'assets/images/app_icon.png',
              width: 52,
              height: 52,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: 12),
          // Plaza Logo Text
          Text(
            'Plaza',
            style: TextStyle(
              fontSize: 38,
              fontWeight: FontWeight.w900,
              color: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.08),
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Campus Super-App',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.06),
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 30),

          // Feature highlights
          ..._buildFeatureList(isDark),

          const Spacer(),

          // Bottom tagline
          Padding(
            padding: const EdgeInsets.only(bottom: 40),
            child: Text(
              'plazapro.shop',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.black.withValues(alpha: 0.04),
                letterSpacing: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildFeatureList(bool isDark) {
    final features = [
      '🏠  Student Housing',
      '🛍️  Campus Market',
      '📚  Past Questions',
      '🎉  Campus Events',
      '🍱  Food Delivery',
      '💼  Freelance Services',
    ];

    final textColor = isDark
        ? Colors.white.withValues(alpha: 0.04)
        : Colors.black.withValues(alpha: 0.03);

    return features.map((f) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        f,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
    )).toList();
  }
}
