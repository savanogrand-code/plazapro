import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/campus_colors.dart';
import '../../../core/theme/campus_typography.dart';
import '../../../core/theme/campus_spacing.dart';
import '../../auth/providers/auth_provider.dart';

class AdminShell extends ConsumerWidget {
  final Widget child;
  const AdminShell({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final profile = ref.watch(userProfileProvider).value;
    final user = ref.watch(authUserProvider).value;
    final currentRoute = GoRouterState.of(context).uri.path;
    final isWide = MediaQuery.of(context).size.width >= 960;

    final navItems = [
      _NavItem('Dashboard', Icons.dashboard_outlined, Icons.dashboard_rounded, '/'),
      _NavItem('Verifications', Icons.verified_user_outlined, Icons.verified_user_rounded, '/verifications'),
      _NavItem('Reports', Icons.gavel_outlined, Icons.gavel_rounded, '/reports'),
      _NavItem('Users', Icons.group_outlined, Icons.group_rounded, '/users'),
      _NavItem('Listings', Icons.storefront_outlined, Icons.storefront_rounded, '/listings'),
      _NavItem('Food & Kitchens', Icons.restaurant_outlined, Icons.restaurant_rounded, '/food'),
      _NavItem('Events', Icons.celebration_outlined, Icons.celebration_rounded, '/events'),
      _NavItem('Academics', Icons.menu_book_outlined, Icons.menu_book_rounded, '/academics'),
      _NavItem('Roommates', Icons.people_outline_rounded, Icons.people_rounded, '/roommates'),
      _NavItem('Announcements', Icons.campaign_outlined, Icons.campaign_rounded, '/announcements'),
      _NavItem('Push Alerts', Icons.notifications_active_outlined, Icons.notifications_active_rounded, '/push'),
      _NavItem('Analytics', Icons.insights_outlined, Icons.insights_rounded, '/analytics'),
      _NavItem('Audit Trail', Icons.receipt_long_outlined, Icons.receipt_long_rounded, '/audit'),
    ];

    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final surface = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    return Scaffold(
      backgroundColor: bg,
      body: Row(
        children: [
          // ── Sidebar (On Wide Screens) ──
          if (isWide)
            Container(
              width: 260,
              decoration: BoxDecoration(
                color: surface,
                border: Border(right: BorderSide(color: border)),
              ),
              child: Column(
                children: [
                  // Brand Header
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF1C1917), CampusColors.amber],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(CampusRadius.md),
                          ),
                          child: Center(
                            child: Text(
                              'P',
                              style: GoogleFonts.instrumentSerif(
                                color: CampusColors.onAmber,
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Plaza Admin',
                              style: GoogleFonts.instrumentSerif(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
                              ),
                            ),
                            Text(
                              'FULAFIA Operations',
                              style: CampusTextStyles.labelSM(color: CampusColors.amber),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: border),

                  // Navigation Links
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      itemCount: navItems.length,
                      itemBuilder: (context, index) {
                        final item = navItems[index];
                        final isSelected = currentRoute == item.route ||
                            (item.route != '/' && currentRoute.startsWith(item.route)) ||
                            currentRoute == '/admin${item.route}' ||
                            (item.route != '/' && currentRoute.startsWith('/admin${item.route}'));

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Material(
                            color: isSelected
                                ? CampusColors.amber.withAlpha(isDark ? 30 : 25)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(CampusRadius.md),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(CampusRadius.md),
                              onTap: () {
                                HapticFeedback.selectionClick();
                                context.go(item.route);
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                child: Row(
                                  children: [
                                    Icon(
                                      isSelected ? item.activeIcon : item.icon,
                                      size: 19,
                                      color: isSelected
                                          ? CampusColors.amber
                                          : (isDark
                                              ? CampusColors.textSecondaryDark
                                              : CampusColors.textSecondary),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        item.label,
                                        style: CampusTextStyles.labelMD(
                                          color: isSelected
                                              ? CampusColors.amber
                                              : (isDark
                                                  ? CampusColors.textPrimaryDark
                                                  : CampusColors.textPrimary),
                                        ).copyWith(
                                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    if (isSelected)
                                      Container(
                                        width: 4,
                                        height: 16,
                                        decoration: BoxDecoration(
                                          color: CampusColors.amber,
                                          borderRadius: BorderRadius.circular(2),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  // Admin User Profile Footer
                  Divider(height: 1, color: border),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: CampusColors.amber.withAlpha(30),
                          child: Text(
                            (profile?.fullName ?? user?.email ?? 'A')[0].toUpperCase(),
                            style: const TextStyle(fontWeight: FontWeight.bold, color: CampusColors.amber),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                profile?.fullName ?? 'Admin',
                                style: CampusTextStyles.labelMD(
                                  color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                (profile?.role ?? 'admin').toUpperCase(),
                                style: CampusTextStyles.labelSM(color: CampusColors.amber),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.logout_rounded, size: 18),
                          tooltip: 'Sign Out',
                          onPressed: () async {
                            HapticFeedback.lightImpact();
                            await ref.read(authControllerProvider.notifier).signOut();
                            if (context.mounted) context.go('/signin');
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          // ── Main Content Area ──
          Expanded(
            child: Column(
              children: [
                // Top App Bar for mobile / narrow view
                if (!isWide)
                  Container(
                    height: 56,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: surface,
                      border: Border(bottom: BorderSide(color: border)),
                    ),
                    child: Row(
                      children: [
                        Builder(
                          builder: (ctx) => IconButton(
                            icon: const Icon(Icons.menu_rounded),
                            onPressed: () => Scaffold.of(ctx).openDrawer(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Plaza Admin Console',
                          style: CampusTextStyles.headingMD(
                            color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Active Page Content
                Expanded(child: child),
              ],
            ),
          ),
        ],
      ),
      drawer: isWide
          ? null
          : Drawer(
              backgroundColor: surface,
              child: SafeArea(
                child: ListView(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(18),
                      child: Text(
                        'Plaza Command Center',
                        style: GoogleFonts.instrumentSerif(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Divider(height: 1, color: border),
                    ...navItems.map((item) {
                      final isSelected = currentRoute == item.route;
                      return ListTile(
                        leading: Icon(item.icon, color: isSelected ? CampusColors.amber : null),
                        title: Text(item.label),
                        selected: isSelected,
                        selectedColor: CampusColors.amber,
                        onTap: () {
                          Navigator.pop(context);
                          context.go(item.route);
                        },
                      );
                    }),
                  ],
                ),
              ),
            ),
    );
  }
}

class _NavItem {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final String route;

  const _NavItem(this.label, this.icon, this.activeIcon, this.route);
}
