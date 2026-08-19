import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import '../providers/admin_provider.dart';

class AdminReportsScreen extends ConsumerWidget {
  const AdminReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plaza = context.plaza;
    final theme = Theme.of(context);
    final reportsState = ref.watch(pendingReportsProvider);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        title: const Text('Community Reports & Flags', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: RefreshIndicator(
        color: plaza.accent,
        onRefresh: () async {
          ref.invalidate(pendingReportsProvider);
          ref.invalidate(adminStatsProvider);
          await ref.read(pendingReportsProvider.future);
        },
        child: reportsState.when(
          data: (reports) {
            if (reports.isEmpty) {
              return ListView(
                children: [
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.6,
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.verified_outlined,
                            size: 64,
                            color: plaza.textSecondary,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            'No pending community reports',
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          Text('All flagged content has been reviewed.', style: TextStyle(color: plaza.textSecondary, fontSize: 12)),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.lg),
              itemCount: reports.length,
              separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.md),
              itemBuilder: (context, index) {
                final report = reports[index];
                final profiles = report['profiles'] as Map<String, dynamic>?;
                final reporterName = profiles != null ? profiles['full_name'] : 'Campus Student';
                final targetType = (report['listing_type'] ?? report['target_type'] ?? 'listing').toString();
                final targetId = (report['listing_id'] ?? report['target_id'] ?? '').toString();

                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Colors.redAccent.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.red.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.report_gmailerrorred_rounded, color: Colors.redAccent, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  report['reason'] ?? 'Flagged Content',
                                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                                ),
                                Text(
                                  'Reported by: $reporterName',
                                  style: TextStyle(color: plaza.textSecondary, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.orange.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              targetType.toUpperCase(),
                              style: const TextStyle(
                                color: Colors.orange,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      if (report['description'] != null && report['description'].toString().isNotEmpty) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '"${report['description']}"',
                            style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],

                      Text(
                        'Target ID: $targetId',
                        style: TextStyle(color: plaza.textSecondary, fontSize: 11),
                      ),
                      const SizedBox(height: 14),

                      // Actions row
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _handleDismiss(context, ref, report['id']),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: plaza.textSecondary,
                                side: BorderSide(color: isDark ? Colors.white24 : Colors.black12),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: const Text('Dismiss', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (targetId.isNotEmpty) ...[
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _handleDeactivateTarget(context, ref, report['id'], targetId, targetType),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.redAccent,
                                  side: const BorderSide(color: Colors.redAccent),
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                child: const Text('Deactivate', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () => _handleResolve(context, ref, report['id']),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: const Text('Resolve', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, stack) => Center(
            child: Text('Error: $err', style: TextStyle(color: theme.colorScheme.error)),
          ),
        ),
      ),
    );
  }

  void _handleDismiss(BuildContext context, WidgetRef ref, String reportId) async {
    HapticFeedback.lightImpact();
    final scaffoldMsg = ScaffoldMessenger.of(context);
    try {
      await ref.read(adminRepositoryProvider).updateReportStatus(reportId, 'dismissed');
      ref.invalidate(pendingReportsProvider);
      ref.invalidate(adminStatsProvider);
      scaffoldMsg.showSnackBar(const SnackBar(content: Text('Report dismissed')));
    } catch (e) {
      scaffoldMsg.showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  void _handleResolve(BuildContext context, WidgetRef ref, String reportId) async {
    HapticFeedback.lightImpact();
    final scaffoldMsg = ScaffoldMessenger.of(context);
    try {
      await ref.read(adminRepositoryProvider).updateReportStatus(reportId, 'resolved');
      ref.invalidate(pendingReportsProvider);
      ref.invalidate(adminStatsProvider);
      scaffoldMsg.showSnackBar(const SnackBar(content: Text('Report marked as resolved')));
    } catch (e) {
      scaffoldMsg.showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  void _handleDeactivateTarget(
    BuildContext context,
    WidgetRef ref,
    String reportId,
    String targetId,
    String targetType,
  ) async {
    HapticFeedback.mediumImpact();
    final scaffoldMsg = ScaffoldMessenger.of(context);
    try {
      await ref.read(adminRepositoryProvider).deactivateReportedTarget(targetId, targetType);
      await ref.read(adminRepositoryProvider).updateReportStatus(reportId, 'resolved');
      ref.invalidate(pendingReportsProvider);
      ref.invalidate(adminStatsProvider);
      scaffoldMsg.showSnackBar(const SnackBar(content: Text('Target deactivated & report resolved!')));
    } catch (e) {
      scaffoldMsg.showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }
}
