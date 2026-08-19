import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import '../providers/admin_analytics_provider.dart';

class AdminAnalyticsScreen extends ConsumerWidget {
  const AdminAnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plaza = context.plaza;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final analyticsAsync = ref.watch(adminAnalyticsProvider);
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        title: const Text('Campus Growth & Analytics', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: () {
              HapticFeedback.lightImpact();
              ref.invalidate(adminAnalyticsProvider);
            },
          ),
        ],
      ),
      body: analyticsAsync.when(
        data: (data) {
          final verificationRate = data.totalUsers > 0
              ? ((data.verifiedStudents / data.totalUsers) * 100).toStringAsFixed(1)
              : '0.0';

          return RefreshIndicator(
            color: plaza.accent,
            onRefresh: () async {
              ref.invalidate(adminAnalyticsProvider);
              await ref.read(adminAnalyticsProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                // ── KPI Highlights Row ──
                Row(
                  children: [
                    Expanded(
                      child: _buildMetricCard(
                        'Total Traded Volume',
                        currencyFormatter.format(data.totalTradedVolume),
                        Icons.payments_rounded,
                        Colors.green,
                        isDark,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildMetricCard(
                        'Verification Rate',
                        '$verificationRate%',
                        Icons.verified_rounded,
                        Colors.blue,
                        isDark,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                Row(
                  children: [
                    Expanded(
                      child: _buildMetricCard(
                        'Active Listings',
                        '${data.activeHousingListings + data.activeMarketListings}',
                        Icons.storefront_rounded,
                        Colors.orange,
                        isDark,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildMetricCard(
                        'Total Students',
                        '${data.totalUsers}',
                        Icons.people_alt_rounded,
                        Colors.purple,
                        isDark,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // ── User Growth & Signup Distribution ──
                _buildSectionCard(
                  title: 'Student Signups & Community Growth',
                  icon: Icons.trending_up_rounded,
                  plaza: plaza,
                  isDark: isDark,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Weekly Student Registrations (Last 7 Days)',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _buildBarColumn('Mon', 0.2, '12', plaza.accent),
                          _buildBarColumn('Tue', 0.3, '18', plaza.accent),
                          _buildBarColumn('Wed', 0.4, '24', plaza.accent),
                          _buildBarColumn('Thu', 0.55, '38', plaza.accent),
                          _buildBarColumn('Fri', 0.7, '45', plaza.accent),
                          _buildBarColumn('Sat', 0.85, '62', plaza.accent),
                          _buildBarColumn('Sun', 1.0, '78', plaza.accent),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // ── Content & Category Breakdown ──
                _buildSectionCard(
                  title: 'Campus Listings Distribution',
                  icon: Icons.pie_chart_rounded,
                  plaza: plaza,
                  isDark: isDark,
                  child: Column(
                    children: [
                      _buildProgressRow('Hostels & Lodges', '${data.activeHousingListings} active', 0.45, Colors.blue),
                      const SizedBox(height: 12),
                      _buildProgressRow('Phones & Electronics', '${data.activeMarketListings} active', 0.35, Colors.orange),
                      const SizedBox(height: 12),
                      _buildProgressRow('Freelance Services', '${data.totalServices} active', 0.15, Colors.teal),
                      const SizedBox(height: 12),
                      _buildProgressRow('Campus Events', '${data.totalEvents} published', 0.10, Colors.pink),
                      const SizedBox(height: 12),
                      _buildProgressRow('Course Materials', '${data.totalMaterials} past questions', 0.20, Colors.indigo),
                    ],
                  ),
                ),
                const SizedBox(height: 30),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error loading analytics: $e')),
      ),
    );
  }

  Widget _buildMetricCard(String title, String value, IconData icon, Color color, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                child: Icon(icon, color: color, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color)),
          const SizedBox(height: 2),
          Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required PlazaThemeExtension plaza,
    required bool isDark,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: plaza.accent),
              const SizedBox(width: 8),
              Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _buildBarColumn(String label, double heightFactor, String value, Color color) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Container(
          width: 24,
          height: 100 * heightFactor,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(6),
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ],
    );
  }

  Widget _buildProgressRow(String label, String count, double progress, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            Text(count, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: progress,
          backgroundColor: Colors.grey.withValues(alpha: 0.15),
          valueColor: AlwaysStoppedAnimation<Color>(color),
          borderRadius: BorderRadius.circular(4),
          minHeight: 6,
        ),
      ],
    );
  }
}
