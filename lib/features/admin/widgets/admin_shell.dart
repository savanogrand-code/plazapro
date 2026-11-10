import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/campus_colors.dart';
import '../../../core/theme/campus_typography.dart';
import '../../../core/theme/campus_spacing.dart';
import '../../../core/providers/campus_provider.dart';
import '../../../core/models/campus_model.dart';
import '../../auth/providers/auth_provider.dart';

class AdminShell extends ConsumerWidget {
  final Widget child;
  const AdminShell({super.key, required this.child});

  void _showCampusSwitcherDialog(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeCampus = ref.read(activeCampusProvider);
    final surface = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(CampusSpacing.lg),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(CampusRadius.xl)),
          border: Border(top: BorderSide(color: border)),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: CampusSpacing.md),
                Text('Switch Operational Campus', style: CampusTextStyles.headingLG(color: textPrimary)),
                const SizedBox(height: 4),
                Text(
                  'Scope platform administration metrics and content to a specific campus.',
                  style: CampusTextStyles.bodySM(color: textSecondary),
                ),
                const SizedBox(height: CampusSpacing.lg),
                ...CampusModel.defaultCampuses.map((campus) {
                  final isSelected = activeCampus.id == campus.id;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? CampusColors.amber.withAlpha(isDark ? 40 : 25)
                            : (isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.account_balance_rounded,
                        size: 16,
                        color: isSelected ? CampusColors.amber : textSecondary,
                      ),
                    ),
                    title: Text(
                      campus.name,
                      style: CampusTextStyles.headingSM(
                        color: isSelected ? CampusColors.amber : textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      '${campus.shortName} • ${campus.city}, ${campus.state}',
                      style: CampusTextStyles.bodySM(color: textSecondary),
                    ),
                    trailing: isSelected
                        ? const Icon(Icons.check_circle_rounded, color: CampusColors.amber, size: 20)
                        : null,
                    onTap: () async {
                      HapticFeedback.selectionClick();
                      await ref.read(activeCampusProvider.notifier).setCampus(campus);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  );
                }),
                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final profile = ref.watch(userProfileProvider).value;
    final user = ref.watch(authUserProvider).value;
    final activeCampus = ref.watch(activeCampusProvider);
    final currentRoute = GoRouterState.of(context).uri.path;
    final isWide = MediaQuery.of(context).size.width >= 960;
    final isSuperAdmin = profile?.role == 'super_admin';

    final navItems = [
      _NavItem('Dashboard', Icons.dashboard_outlined, Icons.dashboard_rounded, '/'),
      _NavItem('Verifications', Icons.verified_user_outlined, Icons.verified_user_rounded, '/verifications'),
      _NavItem('Reports', Icons.gavel_outlined, Icons.gavel_rounded, '/reports'),
      _NavItem('Users', Icons.group_outlined, Icons.group_rounded, '/users'),
      _NavItem('Listings', Icons.storefront_outlined, Icons.storefront_rounded, '/listings'),
      _NavItem('Transactions', Icons.receipt_long_outlined, Icons.receipt_long_rounded, '/transactions'),
      _NavItem('Ambassadors', Icons.military_tech_outlined, Icons.military_tech_rounded, '/ambassadors'),
      if (isSuperAdmin)
        _NavItem('Admin Team', Icons.admin_panel_settings_outlined, Icons.admin_panel_settings_rounded, '/team'),
      _NavItem('Food & Kitchens', Icons.restaurant_outlined, Icons.restaurant_rounded, '/food'),
      _NavItem('Events', Icons.celebration_outlined, Icons.celebration_rounded, '/events'),
      _NavItem('Academics', Icons.menu_book_outlined, Icons.menu_book_rounded, '/academics'),
      _NavItem('Roommates', Icons.people_outline_rounded, Icons.people_rounded, '/roommates'),
      _NavItem('Announcements', Icons.campaign_outlined, Icons.campaign_rounded, '/announcements'),
      _NavItem('Push Alerts', Icons.notifications_active_outlined, Icons.notifications_active_rounded, '/push'),
      _NavItem('Analytics', Icons.insights_outlined, Icons.insights_rounded, '/analytics'),
      _NavItem('Audit Trail', Icons.history_outlined, Icons.history_rounded, '/audit'),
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
                  // Brand Header & Campus Switcher
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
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
                                    fontSize: 22,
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
                                  'Operations Console',
                                  style: CampusTextStyles.labelSM(color: CampusColors.amber),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Interactive Campus Switcher Pill
                        InkWell(
                          onTap: () => _showCampusSwitcherDialog(context, ref),
                          borderRadius: BorderRadius.circular(CampusRadius.md),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant,
                              borderRadius: BorderRadius.circular(CampusRadius.md),
                              border: Border.all(color: border),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.school_rounded, size: 16, color: CampusColors.amber),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    activeCampus.shortName,
                                    style: CampusTextStyles.labelMD(
                                      color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Icon(Icons.unfold_more_rounded, size: 16, color: CampusColors.textSecondary),
                              ],
                            ),
                          ),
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
                                (profile?.role ?? 'admin').replaceAll('_', ' ').toUpperCase(),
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
                          'Plaza Admin',
                          style: CampusTextStyles.headingMD(
                            color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
                          ),
                        ),
                        const Spacer(),
                        InkWell(
                          onTap: () => _showCampusSwitcherDialog(context, ref),
                          borderRadius: BorderRadius.circular(CampusRadius.full),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: CampusColors.amber.withAlpha(isDark ? 40 : 25),
                              borderRadius: BorderRadius.circular(CampusRadius.full),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(activeCampus.shortName, style: CampusTextStyles.labelSM(color: CampusColors.amber)),
                                const SizedBox(width: 4),
                                const Icon(Icons.keyboard_arrow_down_rounded, size: 14, color: CampusColors.amber),
                              ],
                            ),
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Plaza Command Center',
                            style: GoogleFonts.instrumentSerif(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          InkWell(
                            onTap: () {
                              Navigator.pop(context);
                              _showCampusSwitcherDialog(context, ref);
                            },
                            child: Row(
                              children: [
                                const Icon(Icons.school_rounded, size: 16, color: CampusColors.amber),
                                const SizedBox(width: 6),
                                Text(
                                  'Campus: ${activeCampus.shortName}',
                                  style: CampusTextStyles.labelSM(color: CampusColors.amber),
                                ),
                                const Icon(Icons.arrow_drop_down_rounded, size: 18, color: CampusColors.amber),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: border),
                    ...navItems.map((item) {
                      final isSelected = currentRoute == item.route ||
                          (item.route != '/' && currentRoute.startsWith(item.route));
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
