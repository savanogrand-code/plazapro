import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Wraps the entire app in a max-width container on web/desktop.
/// On mobile browsers, it renders the child as-is with no constraints.
///
/// On wide screens (>480px), the app is centered at 430px max width
/// with a branded background and asymmetric left/right informational panels.
class WebResponsiveWrapper extends StatelessWidget {
  final Widget child;

  const WebResponsiveWrapper({super.key, required this.child});

  static const double _maxAppWidth = 430.0;
  static const double _maxDesktopWidth = 1140.0;

  @override
  Widget build(BuildContext context) {
    // On native mobile, skip the wrapper entirely
    if (!kIsWeb) return child;

    return LayoutBuilder(
      builder: (context, constraints) {
        // If the screen is phone-width (narrow browser), skip desktop wrapper
        if (constraints.maxWidth <= _maxAppWidth + 40) {
          return child;
        }

        final isDark = Theme.of(context).brightness == Brightness.dark;
        final isTabletOrDesktop = constraints.maxWidth > 600;
        final appWidth = isTabletOrDesktop
            ? (constraints.maxWidth > _maxDesktopWidth
                ? _maxDesktopWidth
                : constraints.maxWidth)
            : _maxAppWidth;

        return Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF070709) : const Color(0xFFEFECE6),
          ),
          child: Stack(
            children: [
              // Subtle branded side panels (shown when margins are wide enough)
              _buildSideBranding(context, constraints, appWidth, isDark),

              // Centered app frame
              Center(
                child: Container(
                  width: appWidth,
                  height: double.infinity,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0C0B0A) : const Color(0xFFF7F5F0),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.6 : 0.15),
                        blurRadius: 50,
                        spreadRadius: 4,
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

  Widget _buildSideBranding(
    BuildContext context,
    BoxConstraints constraints,
    double appWidth,
    bool isDark,
  ) {
    final sideWidth = (constraints.maxWidth - appWidth) / 2;
    if (sideWidth < 140) return const SizedBox.shrink();

    return Positioned.fill(
      child: Row(
        children: [
          // Left side: Primary Brand Identity (Only place the logo appears)
          SizedBox(
            width: sideWidth,
            child: _buildLeftBrandPanel(isDark),
          ),
          // Center gap (reserved for centered app frame)
          SizedBox(width: appWidth),
          // Right side: Campus Ecosystem Features (No logo duplication)
          SizedBox(
            width: sideWidth,
            child: _buildRightFeaturesPanel(isDark),
          ),
        ],
      ),
    );
  }

  Widget _buildLeftBrandPanel(bool isDark) {
    final primaryColor = isDark ? Colors.white : const Color(0xFF1C1917);
    final secondaryColor = isDark ? Colors.white54 : const Color(0xFF78716C);

    return Padding(
      padding: const EdgeInsets.only(left: 48, right: 32, top: 80, bottom: 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Single Official Logo Emblem
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.asset(
              'assets/images/app_icon.png',
              width: 56,
              height: 56,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Plaza',
            style: TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.w900,
              color: primaryColor.withValues(alpha: 0.85),
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'CAMPUS SUPER-APP',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: const Color(0xFFA16207),
              letterSpacing: 2.5,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'The Premier Multi-Campus\nCommerce & Housing Network',
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              color: secondaryColor.withValues(alpha: 0.7),
            ),
          ),
          const Spacer(),
          Text(
            'app.plazapro.shop',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: secondaryColor.withValues(alpha: 0.5),
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRightFeaturesPanel(bool isDark) {
    final primaryColor = isDark ? Colors.white : const Color(0xFF1C1917);
    final secondaryColor = isDark ? Colors.white54 : const Color(0xFF78716C);

    final features = [
      {'icon': Icons.apartment_rounded, 'title': 'Student Housing', 'desc': 'Verified hostels & rooms'},
      {'icon': Icons.shopping_bag_outlined, 'title': 'Marketplace', 'desc': 'Buy & sell gadgets & books'},
      {'icon': Icons.menu_book_rounded, 'title': 'Academics', 'desc': 'Past questions & handouts'},
      {'icon': Icons.local_activity_outlined, 'title': 'Events', 'desc': 'Tickets & campus dinners'},
      {'icon': Icons.restaurant_rounded, 'title': 'Food Delivery', 'desc': 'Hot meals from campus chefs'},
      {'icon': Icons.work_outline_rounded, 'title': 'Campus Services', 'desc': 'Haircuts, repair & tutors'},
    ];

    return Padding(
      padding: const EdgeInsets.only(left: 32, right: 48, top: 80, bottom: 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'EVERYTHING IN ONE PLACE',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              color: secondaryColor.withValues(alpha: 0.6),
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          ...features.map((f) => Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  f['icon'] as IconData,
                  size: 20,
                  color: primaryColor.withValues(alpha: 0.75),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      f['title'] as String,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: primaryColor.withValues(alpha: 0.75),
                      ),
                    ),
                    Text(
                      f['desc'] as String,
                      style: TextStyle(
                        fontSize: 11,
                        color: secondaryColor.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          )),
          const Spacer(),
          Text(
            'Secure · Fast · PWA Ready',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: secondaryColor.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }
}
