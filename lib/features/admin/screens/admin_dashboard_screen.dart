import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import '../providers/admin_provider.dart';
import '../providers/announcement_provider.dart';

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plaza = context.plaza;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final statsState = ref.watch(adminStatsProvider);
    final activeAnnouncements = ref.watch(activeAnnouncementsProvider);

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        title: const Text('Admin Command Center', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh Metrics',
            onPressed: () {
              HapticFeedback.lightImpact();
              ref.invalidate(adminStatsProvider);
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        color: plaza.accent,
        onRefresh: () async {
          ref.invalidate(adminStatsProvider);
          await ref.read(adminStatsProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            // ── Platform KPI Stats Grid ──
            statsState.when(
              data: (stats) {
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _StatCard(
                            title: 'Pending Verifications',
                            count: stats['pending_verifications'] ?? 0,
                            icon: Icons.verified_user_outlined,
                            color: Colors.orange,
                            onTap: () => context.push('/admin/verifications'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: _StatCard(
                            title: 'Open Reports',
                            count: stats['open_reports'] ?? 0,
                            icon: Icons.report_gmailerrorred_rounded,
                            color: theme.colorScheme.error,
                            onTap: () => context.push('/admin/reports'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: _StatCard(
                            title: 'Total Users',
                            count: stats['total_users'] ?? 0,
                            icon: Icons.group_outlined,
                            color: theme.colorScheme.primary,
                            onTap: () => context.push('/admin/users'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: _StatCard(
                            title: 'Active Listings',
                            count: stats['total_listings'] ?? 0,
                            icon: Icons.storefront_rounded,
                            color: Colors.green,
                            onTap: () => context.push('/admin/listings'),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.xxl),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (err, _) => Center(
                child: Text('Error loading stats: $err', style: TextStyle(color: theme.colorScheme.error)),
              ),
            ),
            const SizedBox(height: 20),

            // ── Platform Analytics CTA Banner ──
            InkWell(
              onTap: () {
                HapticFeedback.lightImpact();
                context.push('/admin/analytics');
              },
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.blue.shade800, plaza.accent],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: plaza.accent.withValues(alpha: 0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Row(
                  children: [
                    Icon(Icons.insights_rounded, color: Colors.white, size: 28),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Platform Growth & Analytics',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'View signup trends, deal volumes, and category distributions',
                            style: TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 14),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // ── 1. Trust & Safety Moderation ──
            _buildSectionHeader('Trust & Safety Moderation', Icons.security_rounded, plaza),
            const SizedBox(height: 10),
            _ActionTile(
              title: 'Review Identity Verifications',
              subtitle: 'Inspect student ID cards and selfies holding ID for verification',
              icon: Icons.verified_user_rounded,
              color: Colors.blue,
              isDark: isDark,
              onTap: () => context.push('/admin/verifications'),
            ),
            const SizedBox(height: 8),
            _ActionTile(
              title: 'Review Content Reports',
              subtitle: 'Resolve flagged listings, fake sellers, and inappropriate posts',
              icon: Icons.gavel_rounded,
              color: Colors.redAccent,
              isDark: isDark,
              onTap: () => context.push('/admin/reports'),
            ),
            const SizedBox(height: 8),
            _ActionTile(
              title: 'User Accounts & Roles',
              subtitle: 'Promote admins, change landlord/student roles, and manage suspensions',
              icon: Icons.manage_accounts_rounded,
              color: Colors.purple,
              isDark: isDark,
              onTap: () => context.push('/admin/users'),
            ),
            const SizedBox(height: 8),
            _ActionTile(
              title: 'Roommate Posts Moderation',
              subtitle: 'Inspect student accommodation hunt and roommate posts',
              icon: Icons.people_alt_rounded,
              color: Colors.teal,
              isDark: isDark,
              onTap: () => context.push('/admin/roommates'),
            ),
            const SizedBox(height: 24),

            // ── 2. Content & Listing Moderation ──
            _buildSectionHeader('Content & Listing Controls', Icons.view_list_rounded, plaza),
            const SizedBox(height: 10),
            _ActionTile(
              title: 'Marketplace & Hostel Moderation',
              subtitle: 'Filter, delist, or delete items and student hostel rooms',
              icon: Icons.storefront_rounded,
              color: Colors.teal,
              isDark: isDark,
              onTap: () => context.push('/admin/listings'),
            ),
            const SizedBox(height: 8),
            _ActionTile(
              title: 'Campus Kitchens & Delivery',
              subtitle: 'Review student kitchens, specialties, and inspect menus',
              icon: Icons.restaurant_rounded,
              color: Colors.deepOrange,
              isDark: isDark,
              onTap: () => context.push('/admin/food'),
            ),
            const SizedBox(height: 8),
            _ActionTile(
              title: 'Past Questions & Course Materials',
              subtitle: 'Verify and approve uploaded past exam questions & handouts',
              icon: Icons.school_rounded,
              color: Colors.indigo,
              isDark: isDark,
              onTap: () => context.push('/admin/academics'),
            ),
            const SizedBox(height: 8),
            _ActionTile(
              title: 'Campus Events Moderation',
              subtitle: 'Review, approve, and verify student workshops & parties',
              icon: Icons.celebration_rounded,
              color: Colors.pinkAccent,
              isDark: isDark,
              onTap: () => context.push('/admin/events'),
            ),
            const SizedBox(height: 24),

            // ── 3. Broadcasts & Operations ──
            _buildSectionHeader('Broadcasts & Platform Operations', Icons.campaign_rounded, plaza),
            const SizedBox(height: 10),
            _ActionTile(
              title: 'Campus Broadcast Announcements',
              subtitle: 'Publish live top-banner announcements (${activeAnnouncements.length} active)',
              icon: Icons.campaign_rounded,
              color: Colors.indigo,
              isDark: isDark,
              onTap: () => context.push('/admin/announcements'),
            ),
            const SizedBox(height: 8),
            _ActionTile(
              title: 'Push Notification Dispatcher',
              subtitle: 'Send targeted FCM lock-screen push alerts to student segments',
              icon: Icons.notifications_active_rounded,
              color: Colors.blue,
              isDark: isDark,
              onTap: () => context.push('/admin/push'),
            ),
            const SizedBox(height: 8),
            _ActionTile(
              title: 'Admin Audit Log & History',
              subtitle: 'Review chronological history of all administrator moderation actions',
              icon: Icons.history_rounded,
              color: Colors.blueGrey,
              isDark: isDark,
              onTap: () => context.push('/admin/audit'),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon, PlazaThemeExtension plaza) {
    return Row(
      children: [
        Icon(icon, size: 18, color: plaza.accent),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final int count;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _StatCard({
    required this.title,
    required this.count,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withValues(alpha: 0.3)),
          boxShadow: isDark
              ? []
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: color,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: TextStyle(
                color: plaza.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool isDark;
  final VoidCallback onTap;

  const _ActionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;

    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(color: plaza.textSecondary, fontSize: 11),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, size: 14, color: plaza.textSecondary),
          ],
        ),
      ),
    );
  }
}
