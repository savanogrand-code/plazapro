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
import 'package:plaza/shared/widgets/campus_empty_state.dart';
import '../providers/admin_audit_provider.dart';

class AdminAuditScreen extends ConsumerStatefulWidget {
  const AdminAuditScreen({super.key});

  @override
  ConsumerState<AdminAuditScreen> createState() => _AdminAuditScreenState();
}

class _AdminAuditScreenState extends ConsumerState<AdminAuditScreen> {
  String _selectedCategory = 'all';

  final _categories = ['all', 'Verification', 'User', 'Content', 'Broadcast'];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final logs = ref.watch(adminAuditLogProvider);

    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    final filteredLogs = _selectedCategory == 'all'
        ? logs
        : logs.where((l) => l.category.toLowerCase() == _selectedCategory.toLowerCase()).toList();

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(
          'Admin Audit Trail',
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
            tooltip: 'Refresh Logs',
            onPressed: () {
              HapticFeedback.lightImpact();
              ref.read(adminAuditLogProvider.notifier).fetchLogs();
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Category filter row
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: CampusSpacing.pagePadding,
              vertical: CampusSpacing.sm,
            ),
            child: Row(
              children: _categories.map((cat) {
                final isSelected = _selectedCategory == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedCategory = cat);
                    },
                    borderRadius: BorderRadius.circular(CampusRadius.full),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? CampusColors.amber
                            : (isDark ? CampusColors.surfaceDark : CampusColors.surface),
                        borderRadius: BorderRadius.circular(CampusRadius.full),
                        border: Border.all(color: isSelected ? CampusColors.amber : border),
                      ),
                      child: Text(
                        cat == 'all' ? 'All Activities' : cat,
                        style: CampusTextStyles.labelMD(
                          color: isSelected ? Colors.white : (isDark ? textPrimary : textSecondary),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 4),

          // Log list
          Expanded(
            child: RefreshIndicator(
              color: CampusColors.amber,
              onRefresh: () async {
                await ref.read(adminAuditLogProvider.notifier).fetchLogs();
              },
              child: filteredLogs.isEmpty
                  ? Center(
                      child: CampusEmptyState(
                        icon: Icons.history_rounded,
                        title: 'No Audit Records',
                        body: 'No moderation or administrative actions recorded under this filter.',
                        ctaLabel: 'Refresh Audit Log',
                        onCta: () => ref.read(adminAuditLogProvider.notifier).fetchLogs(),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        horizontal: CampusSpacing.pagePadding,
                        vertical: CampusSpacing.sm,
                      ),
                      itemCount: filteredLogs.length,
                      separatorBuilder: (_, index) => const SizedBox(height: CampusSpacing.sm),
                      itemBuilder: (context, index) {
                        final item = filteredLogs[index];

                        return CampusCard(
                          padding: const EdgeInsets.all(CampusSpacing.md),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: item.color.withAlpha(isDark ? 40 : 25),
                                  borderRadius: BorderRadius.circular(CampusRadius.sm),
                                ),
                                child: Icon(item.icon, color: item.color, size: 20),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            item.action,
                                            style: CampusTextStyles.headingSM(color: textPrimary),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        Text(
                                          DateFormat.jm().format(item.timestamp),
                                          style: CampusTextStyles.meta(color: textSecondary),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      item.target,
                                      style: CampusTextStyles.bodySM(color: textSecondary),
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: item.color.withAlpha(isDark ? 30 : 18),
                                            borderRadius: BorderRadius.circular(CampusRadius.xs),
                                          ),
                                          child: Text(
                                            'By ${item.adminName}',
                                            style: CampusTextStyles.labelSM(color: item.color),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          '•  ${DateFormat.yMMMd().format(item.timestamp)}',
                                          style: CampusTextStyles.meta(color: textSecondary),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
