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
import '../providers/admin_transactions_provider.dart';

class AdminTransactionsScreen extends ConsumerStatefulWidget {
  const AdminTransactionsScreen({super.key});

  @override
  ConsumerState<AdminTransactionsScreen> createState() => _AdminTransactionsScreenState();
}

class _AdminTransactionsScreenState extends ConsumerState<AdminTransactionsScreen> {
  String _searchQuery = '';
  String _selectedStatusFilter = 'all'; // 'all', 'success', 'pending', 'failed'

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final transactionsAsync = ref.watch(adminTransactionsProvider);
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final surface = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(
          'Paystack Transactions',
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
            tooltip: 'Refresh Transactions',
            onPressed: () {
              HapticFeedback.lightImpact();
              ref.invalidate(adminTransactionsProvider);
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Search input
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.pagePadding, vertical: 8),
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(CampusRadius.md),
                border: Border.all(color: border),
              ),
              child: TextField(
                style: CampusTextStyles.bodyMD(color: textPrimary),
                decoration: InputDecoration(
                  hintText: 'Search by reference, student name, or purpose...',
                  hintStyle: CampusTextStyles.bodySM(color: textSecondary),
                  prefixIcon: const Icon(Icons.search_rounded, size: 20, color: CampusColors.amber),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                onChanged: (val) => setState(() => _searchQuery = val.toLowerCase().trim()),
              ),
            ),
          ),

          // Status filter row
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.pagePadding, vertical: 4),
            child: Row(
              children: [
                _buildStatusChip('all', 'All Payments'),
                const SizedBox(width: 8),
                _buildStatusChip('success', 'Successful'),
                const SizedBox(width: 8),
                _buildStatusChip('pending', 'Pending Verification'),
                const SizedBox(width: 8),
                _buildStatusChip('failed', 'Failed'),
              ],
            ),
          ),
          const SizedBox(height: 6),

          // Transaction list
          Expanded(
            child: transactionsAsync.when(
              data: (transactions) {
                final filtered = transactions.where((t) {
                  final matchesSearch = _searchQuery.isEmpty ||
                      t.reference.toLowerCase().contains(_searchQuery) ||
                      t.userName.toLowerCase().contains(_searchQuery) ||
                      t.userEmail.toLowerCase().contains(_searchQuery) ||
                      t.purpose.toLowerCase().contains(_searchQuery);

                  final matchesStatus = _selectedStatusFilter == 'all' ||
                      t.status.toLowerCase() == _selectedStatusFilter.toLowerCase();

                  return matchesSearch && matchesStatus;
                }).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: CampusEmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: 'No Transactions Found',
                      body: 'No payment records match your filters.',
                      ctaLabel: 'Reset Filters',
                      onCta: () {
                        setState(() {
                          _searchQuery = '';
                          _selectedStatusFilter = 'all';
                        });
                      },
                    ),
                  );
                }

                return ListView.separated(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: CampusSpacing.pagePadding,
                    vertical: CampusSpacing.sm,
                  ),
                  itemCount: filtered.length,
                  separatorBuilder: (_, index) => const SizedBox(height: CampusSpacing.sm),
                  itemBuilder: (context, index) {
                    final item = filtered[index];
                    final isSuccess = item.status == 'success';
                    final isPending = item.status == 'pending';
                    final statusColor = isSuccess
                        ? CampusColors.success
                        : (isPending ? CampusColors.amber : CampusColors.error);

                    return CampusCard(
                      onTap: () => _showTransactionDetails(context, item, currencyFormatter),
                      padding: const EdgeInsets.all(CampusSpacing.md),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: statusColor.withAlpha(isDark ? 35 : 22),
                              borderRadius: BorderRadius.circular(CampusRadius.md),
                            ),
                            child: Icon(
                              isSuccess
                                  ? Icons.check_circle_rounded
                                  : (isPending ? Icons.hourglass_top_rounded : Icons.error_rounded),
                              color: statusColor,
                              size: 22,
                            ),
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
                                        item.purpose,
                                        style: CampusTextStyles.headingSM(color: textPrimary),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Text(
                                      currencyFormatter.format(item.amount),
                                      style: CampusTextStyles.headingSM(color: CampusColors.amber),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      '${item.userName} • ${item.campus}',
                                      style: CampusTextStyles.bodySM(color: textSecondary),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: statusColor.withAlpha(isDark ? 30 : 18),
                                        borderRadius: BorderRadius.circular(CampusRadius.xs),
                                      ),
                                      child: Text(
                                        item.status.toUpperCase(),
                                        style: CampusTextStyles.labelSM(color: statusColor),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Icon(Icons.tag_rounded, size: 12, color: textSecondary),
                                    const SizedBox(width: 2),
                                    Text(
                                      item.reference,
                                      style: CampusTextStyles.meta(color: textSecondary),
                                    ),
                                    const Spacer(),
                                    Text(
                                      DateFormat.MMMd().add_jm().format(item.createdAt),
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
                );
              },
              loading: () => const Center(
                child: CircularProgressIndicator(color: CampusColors.amber),
              ),
              error: (err, _) => Center(
                child: Text('Error loading transactions: $err', style: CampusTextStyles.bodyMD(color: CampusColors.error)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(String key, String label) {
    final isSelected = _selectedStatusFilter == key;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedStatusFilter = key);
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
          label,
          style: CampusTextStyles.labelMD(
            color: isSelected ? Colors.white : (isDark ? textPrimary : textSecondary),
          ),
        ),
      ),
    );
  }

  void _showTransactionDetails(BuildContext context, AdminTransactionItem item, NumberFormat currency) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
              const SizedBox(height: CampusSpacing.lg),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Transaction Details', style: CampusTextStyles.headingLG(color: textPrimary)),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: textSecondary, size: 22),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: CampusSpacing.md),

              _buildReceiptRow('Purpose', item.purpose, textPrimary, textSecondary),
              _buildReceiptRow('Amount', currency.format(item.amount), CampusColors.amber, textSecondary, isBold: true),
              _buildReceiptRow('Status', item.status.toUpperCase(), item.status == 'success' ? CampusColors.success : CampusColors.amber, textSecondary),
              _buildReceiptRow('Customer', item.userName, textPrimary, textSecondary),
              _buildReceiptRow('Email', item.userEmail, textPrimary, textSecondary),
              _buildReceiptRow('Payment Channel', item.channel.toUpperCase(), textPrimary, textSecondary),
              _buildReceiptRow('Campus Scoped', item.campus, textPrimary, textSecondary),
              _buildReceiptRow('Date & Time', DateFormat.yMMMd().add_jms().format(item.createdAt), textPrimary, textSecondary),
              const SizedBox(height: CampusSpacing.md),

              // Copy Reference Button
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: item.reference));
                    HapticFeedback.lightImpact();
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Copied reference "${item.reference}" to clipboard!'),
                        backgroundColor: CampusColors.amber,
                      ),
                    );
                  },
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: Text('Copy Paystack Reference (${item.reference})', style: CampusTextStyles.buttonMD(color: textPrimary)),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: border),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReceiptRow(String label, String value, Color valColor, Color labelColor, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: CampusTextStyles.bodySM(color: labelColor)),
          Text(
            value,
            style: isBold
                ? CampusTextStyles.headingSM(color: valColor)
                : CampusTextStyles.bodySM(color: valColor).copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
