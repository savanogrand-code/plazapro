import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/shared/widgets/campus_card.dart';
import 'package:plaza/shared/widgets/campus_empty_state.dart';
import '../providers/admin_provider.dart';

class AdminReportsScreen extends ConsumerWidget {
  const AdminReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reportsState = ref.watch(pendingReportsProvider);

    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(
          'Community Reports & Flags',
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
            tooltip: 'Refresh Reports',
            onPressed: () {
              HapticFeedback.lightImpact();
              ref.invalidate(pendingReportsProvider);
              ref.invalidate(adminStatsProvider);
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        color: CampusColors.amber,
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
                    height: MediaQuery.of(context).size.height * 0.7,
                    child: Center(
                      child: CampusEmptyState(
                        icon: Icons.shield_outlined,
                        title: 'No Pending Reports',
                        body: 'All community safety reports and flagged content have been resolved.',
                        ctaLabel: 'Refresh Feed',
                        onCta: () {
                          HapticFeedback.lightImpact();
                          ref.invalidate(pendingReportsProvider);
                        },
                      ),
                    ),
                  ),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.symmetric(
                horizontal: CampusSpacing.pagePadding,
                vertical: CampusSpacing.lg,
              ),
              itemCount: reports.length,
              separatorBuilder: (context, index) => const SizedBox(height: CampusSpacing.lg),
              itemBuilder: (context, index) {
                final report = reports[index];
                final profiles = report['profiles'] as Map<String, dynamic>?;
                final reporterName = profiles != null ? profiles['full_name'] : 'Campus Student';
                final targetType = (report['listing_type'] ?? report['target_type'] ?? 'listing').toString();
                final targetId = (report['listing_id'] ?? report['target_id'] ?? '').toString();

                return CampusCard(
                  accentTop: true,
                  padding: const EdgeInsets.all(CampusSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header: Icon + Reason + Target Type
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: CampusColors.error.withAlpha(isDark ? 40 : 25),
                              borderRadius: BorderRadius.circular(CampusRadius.sm),
                            ),
                            child: const Icon(Icons.report_problem_rounded, color: CampusColors.error, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  report['reason'] ?? 'Flagged Content Violation',
                                  style: CampusTextStyles.headingSM(color: textPrimary),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Reported by $reporterName',
                                  style: CampusTextStyles.bodySM(color: textSecondary),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: CampusColors.amber.withAlpha(isDark ? 35 : 22),
                              borderRadius: BorderRadius.circular(CampusRadius.full),
                              border: Border.all(color: CampusColors.amber.withAlpha(80)),
                            ),
                            child: Text(
                              targetType.toUpperCase(),
                              style: CampusTextStyles.labelSM(color: CampusColors.amber),
                            ),
                          ),
                        ],
                      ),

                      // Description Quote
                      if (report['description'] != null && report['description'].toString().isNotEmpty) ...[
                        const SizedBox(height: CampusSpacing.md),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant,
                            borderRadius: BorderRadius.circular(CampusRadius.md),
                            border: Border.all(color: border),
                          ),
                          child: Text(
                            '"${report['description']}"',
                            style: CampusTextStyles.bodySM(color: textPrimary).copyWith(
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: CampusSpacing.md),
                      Row(
                        children: [
                          Icon(Icons.tag_rounded, size: 14, color: textSecondary),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Target ID: $targetId',
                              style: CampusTextStyles.meta(color: textSecondary),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: CampusSpacing.lg),

                      // Moderation Action Buttons
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _handleDismiss(context, ref, report['id']),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                side: BorderSide(color: border),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
                              ),
                              child: Text('Dismiss', style: CampusTextStyles.buttonMD(color: textSecondary)),
                            ),
                          ),
                          if (targetId.isNotEmpty) ...[
                            const SizedBox(width: CampusSpacing.sm),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _handleDeactivateTarget(context, ref, report['id'], targetId, targetType),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  side: const BorderSide(color: CampusColors.error),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
                                ),
                                child: Text('Deactivate', style: CampusTextStyles.buttonMD(color: CampusColors.error)),
                              ),
                            ),
                          ],
                          const SizedBox(width: CampusSpacing.sm),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () => _handleResolve(context, ref, report['id']),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: CampusColors.success,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
                              ),
                              child: Text('Resolve', style: CampusTextStyles.buttonMD(color: Colors.white)),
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
          loading: () => const Center(
            child: CircularProgressIndicator(color: CampusColors.amber),
          ),
          error: (err, _) => Center(
            child: Text(
              'Error loading reports: $err',
              style: CampusTextStyles.bodyMD(color: CampusColors.error),
            ),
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
      scaffoldMsg.showSnackBar(
        const SnackBar(
          content: Text('Report dismissed without action.'),
          backgroundColor: CampusColors.amber,
        ),
      );
    } catch (e) {
      scaffoldMsg.showSnackBar(
        SnackBar(content: Text('Dismiss failed: $e'), backgroundColor: CampusColors.error),
      );
    }
  }

  void _handleResolve(BuildContext context, WidgetRef ref, String reportId) async {
    HapticFeedback.lightImpact();
    final scaffoldMsg = ScaffoldMessenger.of(context);
    try {
      await ref.read(adminRepositoryProvider).updateReportStatus(reportId, 'resolved');
      ref.invalidate(pendingReportsProvider);
      ref.invalidate(adminStatsProvider);
      scaffoldMsg.showSnackBar(
        const SnackBar(
          content: Text('Report marked as resolved.'),
          backgroundColor: CampusColors.success,
        ),
      );
    } catch (e) {
      scaffoldMsg.showSnackBar(
        SnackBar(content: Text('Action failed: $e'), backgroundColor: CampusColors.error),
      );
    }
  }

  void _handleDeactivateTarget(
    BuildContext context,
    WidgetRef ref,
    String reportId,
    String targetId,
    String targetType,
  ) async {
    HapticFeedback.heavyImpact();
    final scaffoldMsg = ScaffoldMessenger.of(context);
    try {
      await ref.read(adminRepositoryProvider).deactivateReportedTarget(targetId, targetType);
      await ref.read(adminRepositoryProvider).updateReportStatus(reportId, 'resolved');
      ref.invalidate(pendingReportsProvider);
      ref.invalidate(adminStatsProvider);
      scaffoldMsg.showSnackBar(
        SnackBar(
          content: Text('$targetType deactivated and report resolved.'),
          backgroundColor: CampusColors.error,
        ),
      );
    } catch (e) {
      scaffoldMsg.showSnackBar(
        SnackBar(content: Text('Deactivation failed: $e'), backgroundColor: CampusColors.error),
      );
    }
  }
}
