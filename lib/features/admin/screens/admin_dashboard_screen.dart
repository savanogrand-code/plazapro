import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/shared/widgets/campus_card.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import '../providers/admin_provider.dart';
import '../providers/announcement_provider.dart';

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final statsState = ref.watch(adminStatsProvider);
    final activeAnnouncements = ref.watch(activeAnnouncementsProvider);
    final activeCampus = ref.watch(activeCampusProvider);
    final profile = ref.watch(userProfileProvider).value;
    final isSuperAdmin = profile?.role == 'super_admin';

    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: textPrimary),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
        ),
        title: Row(
          children: [
            Text(
              'Command Center',
              style: GoogleFonts.instrumentSerif(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: CampusColors.amber.withAlpha(isDark ? 35 : 25),
                borderRadius: BorderRadius.circular(CampusRadius.full),
                border: Border.all(color: CampusColors.amber.withAlpha(80)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: CampusColors.amber,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    activeCampus.shortName,
                    style: CampusTextStyles.labelSM(color: CampusColors.amber),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: textPrimary),
            tooltip: 'Refresh Metrics',
            onPressed: () {
              HapticFeedback.lightImpact();
              ref.invalidate(adminStatsProvider);
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        color: CampusColors.amber,
        onRefresh: () async {
          ref.invalidate(adminStatsProvider);
          await ref.read(adminStatsProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: CampusSpacing.pagePadding,
            vertical: CampusSpacing.lg,
          ),
          children: [
            // ── Platform KPI Stats Grid ──
            statsState.when(
              data: (stats) {
                final kpiItems = [
                  _KpiStatCard(
                    title: 'Pending Verifications',
                    count: stats['pending_verifications'] ?? 0,
                    icon: Icons.hourglass_top_rounded,
                    accentColor: CampusColors.amber,
                    onTap: () => context.push('/admin/verifications'),
                  ),
                  _KpiStatCard(
                    title: 'Verified Members',
                    count: stats['verified_users'] ?? 0,
                    icon: Icons.verified_rounded,
                    accentColor: CampusColors.success,
                    onTap: () => context.push('/admin/verifications'),
                  ),
                  _KpiStatCard(
                    title: 'Open Reports',
                    count: stats['open_reports'] ?? 0,
                    icon: Icons.report_gmailerrorred_rounded,
                    accentColor: CampusColors.error,
                    onTap: () => context.push('/admin/reports'),
                  ),
                  _KpiStatCard(
                    title: 'Campus Users',
                    count: stats['total_users'] ?? 0,
                    icon: Icons.group_outlined,
                    accentColor: const Color(0xFF8B5CF6),
                    onTap: () => context.push('/admin/users'),
                  ),
                  _KpiStatCard(
                    title: 'Active Listings',
                    count: stats['total_listings'] ?? 0,
                    icon: Icons.storefront_rounded,
                    accentColor: CampusColors.info,
                    onTap: () => context.push('/admin/listings'),
                  ),
                  _KpiStatCard(
                    title: 'Transactions',
                    count: stats['total_transactions'] ?? 0,
                    icon: Icons.receipt_long_rounded,
                    accentColor: const Color(0xFF10B981),
                    onTap: () => context.push('/admin/transactions'),
                  ),
                ];

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final isDesktop = constraints.maxWidth >= 760;
                    if (isDesktop) {
                      return Column(
                        children: [
                          Row(
                            children: [
                              Expanded(child: kpiItems[0]),
                              const SizedBox(width: CampusSpacing.md),
                              Expanded(child: kpiItems[1]),
                              const SizedBox(width: CampusSpacing.md),
                              Expanded(child: kpiItems[2]),
                            ],
                          ),
                          const SizedBox(height: CampusSpacing.md),
                          Row(
                            children: [
                              Expanded(child: kpiItems[3]),
                              const SizedBox(width: CampusSpacing.md),
                              Expanded(child: kpiItems[4]),
                              const SizedBox(width: CampusSpacing.md),
                              Expanded(child: kpiItems[5]),
                            ],
                          ),
                        ],
                      );
                    } else {
                      return Column(
                        children: [
                          Row(
                            children: [
                              Expanded(child: kpiItems[0]),
                              const SizedBox(width: CampusSpacing.md),
                              Expanded(child: kpiItems[1]),
                            ],
                          ),
                          const SizedBox(height: CampusSpacing.md),
                          Row(
                            children: [
                              Expanded(child: kpiItems[2]),
                              const SizedBox(width: CampusSpacing.md),
                              Expanded(child: kpiItems[3]),
                            ],
                          ),
                          const SizedBox(height: CampusSpacing.md),
                          Row(
                            children: [
                              Expanded(child: kpiItems[4]),
                              const SizedBox(width: CampusSpacing.md),
                              Expanded(child: kpiItems[5]),
                            ],
                          ),
                        ],
                      );
                    }
                  },
                );
              },
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: CircularProgressIndicator(color: CampusColors.amber),
                ),
              ),
              error: (err, _) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text(
                    'Error loading metrics: $err',
                    style: CampusTextStyles.bodySM(color: CampusColors.error),
                  ),
                ),
              ),
            ),
            const SizedBox(height: CampusSpacing.xl),

            // ── Platform Analytics CTA Banner ──
            CampusCard(
              accentTop: true,
              onTap: () {
                HapticFeedback.lightImpact();
                context.push('/admin/analytics');
              },
              padding: const EdgeInsets.all(CampusSpacing.lg),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: CampusColors.amber.withAlpha(isDark ? 40 : 25),
                      borderRadius: BorderRadius.circular(CampusRadius.md),
                    ),
                    child: const Icon(Icons.insights_rounded, color: CampusColors.amber, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Platform Growth & Analytics',
                          style: CampusTextStyles.headingSM(color: textPrimary),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'View user signups, listings by category, and transaction volume',
                          style: CampusTextStyles.bodySM(color: textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.arrow_forward_ios_rounded, color: textSecondary, size: 14),
                ],
              ),
            ),
            const SizedBox(height: CampusSpacing.xxl),

            // ── 1. Trust & Safety Moderation ──
            _SectionHeader(title: 'Trust & Safety Moderation', icon: Icons.security_rounded),
            const SizedBox(height: CampusSpacing.sm),
            _CampusActionTile(
              title: 'Review Identity Verifications',
              subtitle: 'Verify student ID cards and facial verification selfies',
              icon: Icons.verified_user_rounded,
              iconColor: CampusColors.amber,
              onTap: () => context.push('/admin/verifications'),
            ),
            const SizedBox(height: CampusSpacing.sm),
            _CampusActionTile(
              title: 'Review Content Reports',
              subtitle: 'Investigate reported listings, spam sellers, and flagged content',
              icon: Icons.gavel_rounded,
              iconColor: CampusColors.error,
              onTap: () => context.push('/admin/reports'),
            ),
            const SizedBox(height: CampusSpacing.sm),
            _CampusActionTile(
              title: 'User Accounts & Roles',
              subtitle: 'Manage student/landlord status, permissions, and suspensions',
              icon: Icons.manage_accounts_rounded,
              iconColor: const Color(0xFF8B5CF6),
              onTap: () => context.push('/admin/users'),
            ),
            const SizedBox(height: CampusSpacing.sm),
            _CampusActionTile(
              title: 'Roommate Posts Moderation',
              subtitle: 'Review student accommodation requests and roommate matches',
              icon: Icons.people_alt_rounded,
              iconColor: const Color(0xFF0D9488),
              onTap: () => context.push('/admin/roommates'),
            ),
            const SizedBox(height: CampusSpacing.xxl),

            // ── 2. Content & Listing Moderation ──
            _SectionHeader(title: 'Content & Listing Controls', icon: Icons.view_list_rounded),
            const SizedBox(height: CampusSpacing.sm),
            _CampusActionTile(
              title: 'Marketplace & Hostel Listings',
              subtitle: 'Delist, delete, or boost marketplace items and hostel rooms',
              icon: Icons.storefront_rounded,
              iconColor: CampusColors.amber,
              onTap: () => context.push('/admin/listings'),
            ),
            const SizedBox(height: CampusSpacing.sm),
            _CampusActionTile(
              title: 'Food & Campus Kitchens',
              subtitle: 'Moderate student meal vendors, cafeteria menus, and daily specials',
              icon: Icons.restaurant_rounded,
              iconColor: const Color(0xFFF97316),
              onTap: () => context.push('/admin/food'),
            ),
            const SizedBox(height: CampusSpacing.sm),
            _CampusActionTile(
              title: 'Past Questions & Academics',
              subtitle: 'Verify uploaded past exam questions, lecture notes, and PDFs',
              icon: Icons.school_rounded,
              iconColor: const Color(0xFF6366F1),
              onTap: () => context.push('/admin/academics'),
            ),
            const SizedBox(height: CampusSpacing.sm),
            _CampusActionTile(
              title: '⚡ AI Academic Ingestion Studio',
              subtitle: 'Bulk scan, vision OCR, clean gold watermarking, and batch publishing',
              icon: Icons.auto_awesome_rounded,
              iconColor: CampusColors.amber,
              onTap: () => context.push('/admin/academics/ingest'),
            ),
            const SizedBox(height: CampusSpacing.sm),
            _CampusActionTile(
              title: 'Campus Events Moderation',
              subtitle: 'Review, approve, and verify student workshops, seminars, and events',
              icon: Icons.celebration_rounded,
              iconColor: const Color(0xFFEC4899),
              onTap: () => context.push('/admin/events'),
            ),
            const SizedBox(height: CampusSpacing.xxl),

            // ── 3. Revenue & Campus Growth ──
            _SectionHeader(title: 'Revenue & Campus Growth', icon: Icons.payments_rounded),
            const SizedBox(height: CampusSpacing.sm),
            _CampusActionTile(
              title: 'Paystack Transactions',
              subtitle: 'Monitor student payments, listing boosts, and transaction statuses',
              icon: Icons.receipt_long_rounded,
              iconColor: CampusColors.success,
              onTap: () => context.push('/admin/transactions'),
            ),
            const SizedBox(height: CampusSpacing.sm),
            _CampusActionTile(
              title: 'Campus Ambassadors',
              subtitle: 'Manage student reps, set commission rates, and track referral stats',
              icon: Icons.military_tech_rounded,
              iconColor: CampusColors.amber,
              onTap: () => context.push('/admin/ambassadors'),
            ),
            if (isSuperAdmin) ...[
              const SizedBox(height: CampusSpacing.sm),
              _CampusActionTile(
                title: 'Admin Team & Roles',
                subtitle: 'Super Admin only: invite moderators, assign roles, and revoke staff access',
                icon: Icons.admin_panel_settings_rounded,
                iconColor: const Color(0xFFDC2626),
                onTap: () => context.push('/admin/team'),
              ),
            ],
            const SizedBox(height: CampusSpacing.xxl),

            // ── 4. Broadcasts & Operations ──
            _SectionHeader(title: 'Broadcasts & Operations', icon: Icons.campaign_rounded),
            const SizedBox(height: CampusSpacing.sm),
            _CampusActionTile(
              title: 'Campus Broadcast Announcements',
              subtitle: 'Publish high-visibility alerts (${activeAnnouncements.length} active)',
              icon: Icons.campaign_rounded,
              iconColor: const Color(0xFF6366F1),
              onTap: () => context.push('/admin/announcements'),
            ),
            const SizedBox(height: CampusSpacing.sm),
            _CampusActionTile(
              title: 'Push Notification Dispatcher',
              subtitle: 'Send lock-screen FCM push alerts to student segments',
              icon: Icons.notifications_active_rounded,
              iconColor: CampusColors.amber,
              onTap: () => context.push('/admin/push'),
            ),
            const SizedBox(height: CampusSpacing.sm),
            _CampusActionTile(
              title: 'Admin Audit Log & History',
              subtitle: 'Chronological timeline of all moderation actions and security events',
              icon: Icons.history_rounded,
              iconColor: textSecondary,
              onTap: () => context.push('/admin/audit'),
            ),
            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;

  const _SectionHeader({required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 17, color: CampusColors.amber),
          const SizedBox(width: 8),
          Text(
            title,
            style: CampusTextStyles.headingSM(color: textPrimary),
          ),
        ],
      ),
    );
  }
}

class _KpiStatCard extends StatelessWidget {
  final String title;
  final int count;
  final IconData icon;
  final Color accentColor;
  final VoidCallback onTap;

  const _KpiStatCard({
    required this.title,
    required this.count,
    required this.icon,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return CampusCard(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      padding: const EdgeInsets.all(CampusSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: accentColor.withAlpha(isDark ? 40 : 25),
                  borderRadius: BorderRadius.circular(CampusRadius.sm),
                ),
                child: Icon(icon, color: accentColor, size: 20),
              ),
              Text(
                '$count',
                style: CampusTextStyles.headingXL(color: accentColor),
              ),
            ],
          ),
          const SizedBox(height: CampusSpacing.md),
          Text(
            title,
            style: CampusTextStyles.labelMD(color: textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _CampusActionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  const _CampusActionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return CampusCard(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconColor.withAlpha(isDark ? 35 : 22),
              borderRadius: BorderRadius.circular(CampusRadius.md),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: CampusTextStyles.headingSM(color: textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: CampusTextStyles.bodySM(color: textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.arrow_forward_ios_rounded, size: 13, color: textSecondary),
        ],
      ),
    );
  }
}
