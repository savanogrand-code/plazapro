import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' hide TextDirection;

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/shared/widgets/campus_card.dart';
import '../providers/admin_analytics_provider.dart';
import '../providers/admin_campus_provider.dart';

class AdminAnalyticsScreen extends ConsumerWidget {
  const AdminAnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final analyticsAsync = ref.watch(adminAnalyticsProvider);
    final campus = adminCampusLabel(ref, ref.watch(adminCampusProvider));

    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(
          'Analytics · $campus',
          style: GoogleFonts.instrumentSerif(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: textPrimary,
          ),
        ),
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: textPrimary),
          onPressed: () => context.canPop() ? context.pop() : context.go('/dashboard'),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: textPrimary),
            tooltip: 'Refresh Metrics',
            onPressed: () {
              HapticFeedback.lightImpact();
              ref.invalidate(adminAnalyticsProvider);
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: analyticsAsync.when(
        data: (data) {
          final most = data.weeklySignups.map((w) => w.$2).reduce((a, b) => a > b ? a : b);

          return RefreshIndicator(
            color: CampusColors.amber,
            onRefresh: () async {
              ref.invalidate(adminAnalyticsProvider);
              await ref.read(adminAnalyticsProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.symmetric(
                horizontal: CampusSpacing.pagePadding,
                vertical: CampusSpacing.lg,
              ),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _AnalyticsKpiCard(title: 'People', value: '${data.people}', icon: Icons.people_alt_rounded, accentColor: const Color(0xFF8B5CF6)),
                    ),
                    const SizedBox(width: CampusSpacing.md),
                    Expanded(
                      child: _AnalyticsKpiCard(title: 'Verified people', value: '${data.verified}', icon: Icons.verified_rounded, accentColor: CampusColors.amber),
                    ),
                  ],
                ),
                const SizedBox(height: CampusSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: _AnalyticsKpiCard(title: 'Active lodges', value: '${data.lodges}', icon: Icons.apartment_rounded, accentColor: CampusColors.info),
                    ),
                    const SizedBox(width: CampusSpacing.md),
                    Expanded(
                      child: _AnalyticsKpiCard(title: 'Active market items', value: '${data.items}', icon: Icons.storefront_rounded, accentColor: CampusColors.success),
                    ),
                  ],
                ),
                const SizedBox(height: CampusSpacing.xl),
                CampusCard(
                  padding: const EdgeInsets.all(CampusSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('New people each week', style: CampusTextStyles.headingSM(color: textPrimary)),
                      const SizedBox(height: 2),
                      Text('The last eight weeks. Weeks start on Monday.', style: CampusTextStyles.bodySM(color: textSecondary)),
                      const SizedBox(height: CampusSpacing.lg),
                      for (final (week, n) in data.weeklySignups)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _CategoryBarRow(label: DateFormat('d MMM').format(week), count: n, total: most, color: CampusColors.amber),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: CampusSpacing.lg),
                CampusCard(
                  padding: const EdgeInsets.all(CampusSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('What\'s on Plaza', style: CampusTextStyles.headingSM(color: textPrimary)),
                      const SizedBox(height: 2),
                      Text('Everything people can see now.', style: CampusTextStyles.bodySM(color: textSecondary)),
                      const SizedBox(height: CampusSpacing.lg),
                      for (final (label, n) in [
                        ('Market items', data.items),
                        ('Lodges', data.lodges),
                        ('Services', data.services),
                        ('Events', data.events),
                        ('Study materials', data.materials),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _CategoryBarRow(label: label, count: n, total: data.listings, color: CampusColors.info),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: CampusSpacing.lg),
                const SizedBox(height: 48),
              ],
            ),
          );
        },
        loading: () => const Center(
          child: CircularProgressIndicator(color: CampusColors.amber),
        ),
        error: (e, _) => Center(
          child: Text('Error loading analytics: $e', style: CampusTextStyles.bodyMD(color: CampusColors.error)),
        ),
      ),
    );
  }
}

class _AnalyticsKpiCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color accentColor;

  const _AnalyticsKpiCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return CampusCard(
      padding: const EdgeInsets.all(CampusSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: accentColor.withAlpha(isDark ? 40 : 25),
                  borderRadius: BorderRadius.circular(CampusRadius.sm),
                ),
                child: Icon(icon, color: accentColor, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: CampusTextStyles.headingMD(color: textPrimary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: CampusTextStyles.meta(color: textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _CategoryBarRow extends StatelessWidget {
  final String label;
  final int count;
  final int total;
  final Color color;

  const _CategoryBarRow({
    required this.label,
    required this.count,
    required this.total,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final fraction = total > 0 ? (count / total).clamp(0.0, 1.0) : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: CampusTextStyles.bodySM(color: textPrimary)),
            Text('$count', style: CampusTextStyles.labelMD(color: color)),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(CampusRadius.full),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 7,
            backgroundColor: isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
