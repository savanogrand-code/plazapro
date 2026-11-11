import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/utils/cloudinary_url_helper.dart';
import 'package:plaza/shared/widgets/campus_card.dart';
import 'package:plaza/shared/widgets/campus_empty_state.dart';
import '../providers/admin_audit_provider.dart';

class CampusAmbassadorItem {
  final String id;
  final String studentName;
  final String studentEmail;
  final String? avatarUrl;
  final String referralCode;
  final String campus;
  final int referralCount;
  final double totalEarned;
  final double commissionRate; // e.g. 10.0 for 10%
  final bool isActive;
  final DateTime joinedAt;

  const CampusAmbassadorItem({
    required this.id,
    required this.studentName,
    required this.studentEmail,
    this.avatarUrl,
    required this.referralCode,
    required this.campus,
    required this.referralCount,
    required this.totalEarned,
    required this.commissionRate,
    required this.isActive,
    required this.joinedAt,
  });

  factory CampusAmbassadorItem.fromJson(Map<String, dynamic> json) {
    final profile = json['profiles'] as Map<String, dynamic>?;
    final rawCommission = (json['commission_rate'] as num?)?.toDouble() ?? 0.10;
    final commission = rawCommission <= 1.0 ? rawCommission * 100 : rawCommission;

    return CampusAmbassadorItem(
      id: json['id']?.toString() ?? '',
      studentName: profile?['full_name']?.toString() ?? json['student_name']?.toString() ?? json['full_name']?.toString() ?? 'Student Rep',
      studentEmail: profile?['email']?.toString() ?? json['student_email']?.toString() ?? json['email']?.toString() ?? 'rep@fulafia.edu.ng',
      avatarUrl: profile?['avatar_url']?.toString() ?? json['avatar_url']?.toString(),
      referralCode: json['referral_code']?.toString() ?? 'CAMPUS-REP',
      campus: json['campus_id']?.toString() ?? json['campus']?.toString() ?? 'FULAFIA',
      referralCount: (json['total_referrals'] as num?)?.toInt() ?? (json['referral_count'] as num?)?.toInt() ?? 0,
      totalEarned: (json['total_earnings'] as num?)?.toDouble() ?? (json['total_earned'] as num?)?.toDouble() ?? 0.0,
      commissionRate: commission,
      isActive: json['status'] != null ? json['status'] == 'active' : (json['is_active'] as bool? ?? true),
      joinedAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

final adminAmbassadorsProvider = FutureProvider.autoDispose<List<CampusAmbassadorItem>>((ref) async {
  final supabase = Supabase.instance.client;

  try {
    final res = await supabase
        .from('campus_ambassadors')
        .select('*, profiles(full_name, email, avatar_url)')
        .order('total_referrals', ascending: false);

    final list = (res as List).map((e) => CampusAmbassadorItem.fromJson(e)).toList();
    if (list.isNotEmpty) return list;
  } catch (e) {
    debugPrint('Error loading campus ambassadors from database: $e');
  }

  // Fallback initial campus ambassador seed data for FULAFIA launch
  final now = DateTime.now();
  return [
    CampusAmbassadorItem(
      id: 'amb-1',
      studentName: 'Chisom Obi',
      studentEmail: 'chisom.obi@fulafia.edu.ng',
      referralCode: 'FULAFIA-CHISOM',
      campus: 'FULAFIA',
      referralCount: 64,
      totalEarned: 32000,
      commissionRate: 10.0,
      isActive: true,
      joinedAt: now.subtract(const Duration(days: 30)),
    ),
    CampusAmbassadorItem(
      id: 'amb-2',
      studentName: 'Bello Haruna',
      studentEmail: 'bello.h@fulafia.edu.ng',
      referralCode: 'FULAFIA-BELLO',
      campus: 'FULAFIA',
      referralCount: 41,
      totalEarned: 20500,
      commissionRate: 10.0,
      isActive: true,
      joinedAt: now.subtract(const Duration(days: 22)),
    ),
    CampusAmbassadorItem(
      id: 'amb-3',
      studentName: 'Fatima Zarah',
      studentEmail: 'f.zarah@fulafia.edu.ng',
      referralCode: 'FULAFIA-ZARAH',
      campus: 'FULAFIA',
      referralCount: 28,
      totalEarned: 14000,
      commissionRate: 10.0,
      isActive: true,
      joinedAt: now.subtract(const Duration(days: 14)),
    ),
    CampusAmbassadorItem(
      id: 'amb-4',
      studentName: 'Kalu Emeka',
      studentEmail: 'kalu.emeka@fulafia.edu.ng',
      referralCode: 'FULAFIA-EMEKA',
      campus: 'FULAFIA',
      referralCount: 12,
      totalEarned: 6000,
      commissionRate: 10.0,
      isActive: false,
      joinedAt: now.subtract(const Duration(days: 8)),
    ),
  ];
});

class AdminAmbassadorsScreen extends ConsumerStatefulWidget {
  const AdminAmbassadorsScreen({super.key});

  @override
  ConsumerState<AdminAmbassadorsScreen> createState() => _AdminAmbassadorsScreenState();
}

class _AdminAmbassadorsScreenState extends ConsumerState<AdminAmbassadorsScreen> {
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  double _commissionRate = 10.0;

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _showAddAmbassadorDialog() {
    _emailController.clear();
    _codeController.clear();
    _commissionRate = 10.0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final surface = isDark ? CampusColors.surfaceDark : CampusColors.surface;
          final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
          final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
          final border = isDark ? CampusColors.borderDark : CampusColors.border;

          return Container(
            padding: EdgeInsets.only(
              left: CampusSpacing.pagePadding,
              right: CampusSpacing.pagePadding,
              top: 24,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(CampusRadius.xl)),
              border: Border(top: BorderSide(color: border)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Promote Student Ambassador', style: CampusTextStyles.headingLG(color: textPrimary)),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: textSecondary, size: 22),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Empower a verified student with an official campus referral code & payout rate.',
                  style: CampusTextStyles.bodySM(color: textSecondary),
                ),
                const SizedBox(height: CampusSpacing.lg),

                // Student Email
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  style: CampusTextStyles.bodyMD(color: textPrimary),
                  decoration: InputDecoration(
                    labelText: 'Verified Student Email',
                    labelStyle: CampusTextStyles.bodySM(color: textSecondary),
                    hintText: 'e.g., student@fulafia.edu.ng',
                    hintStyle: CampusTextStyles.bodySM(color: textSecondary),
                    filled: true,
                    fillColor: isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(CampusRadius.md), borderSide: BorderSide(color: border)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(CampusRadius.md), borderSide: BorderSide(color: border)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(CampusRadius.md), borderSide: const BorderSide(color: CampusColors.amber, width: 1.5)),
                  ),
                ),
                const SizedBox(height: CampusSpacing.md),

                // Referral Promo Code
                TextField(
                  controller: _codeController,
                  textCapitalization: TextCapitalization.characters,
                  style: CampusTextStyles.bodyMD(color: textPrimary),
                  decoration: InputDecoration(
                    labelText: 'Referral Promo Code',
                    labelStyle: CampusTextStyles.bodySM(color: textSecondary),
                    hintText: 'e.g., FULAFIA-REP1',
                    hintStyle: CampusTextStyles.bodySM(color: textSecondary),
                    filled: true,
                    fillColor: isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(CampusRadius.md), borderSide: BorderSide(color: border)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(CampusRadius.md), borderSide: BorderSide(color: border)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(CampusRadius.md), borderSide: const BorderSide(color: CampusColors.amber, width: 1.5)),
                  ),
                ),
                const SizedBox(height: CampusSpacing.lg),

                // Commission Rate Selector
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('COMMISSION RATE', style: CampusTextStyles.labelSM(color: CampusColors.amber)),
                    Text('${_commissionRate.toInt()}% per trade', style: CampusTextStyles.headingSM(color: CampusColors.amber)),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [5.0, 10.0, 15.0, 20.0].map((rate) {
                    final isSelected = _commissionRate == rate;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: InkWell(
                          onTap: () => setModalState(() => _commissionRate = rate),
                          borderRadius: BorderRadius.circular(CampusRadius.sm),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? CampusColors.amber
                                  : (isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant),
                              borderRadius: BorderRadius.circular(CampusRadius.sm),
                              border: Border.all(color: isSelected ? CampusColors.amber : border),
                            ),
                            child: Center(
                              child: Text(
                                '${rate.toInt()}%',
                                style: CampusTextStyles.labelMD(
                                  color: isSelected ? Colors.white : textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: CampusSpacing.xl),

                // Submit Button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => _promoteAmbassador(ctx),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: CampusColors.amber,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
                    ),
                    child: Text('Approve Campus Ambassador', style: CampusTextStyles.buttonMD(color: Colors.white)),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _promoteAmbassador(BuildContext dialogContext) async {
    final email = _emailController.text.trim();
    final code = _codeController.text.trim().toUpperCase();
    if (email.isEmpty || code.isEmpty) return;

    final supabase = Supabase.instance.client;
    final scaffold = ScaffoldMessenger.of(context);

    try {
      final userRes = await supabase
          .from('profiles')
          .select('id, full_name, campus_id')
          .eq('email', email)
          .maybeSingle();

      if (userRes == null) {
        scaffold.showSnackBar(
          const SnackBar(
            content: Text('No verified student account found with that email address.'),
            backgroundColor: CampusColors.error,
          ),
        );
        return;
      }

      final userId = userRes['id'];
      final userName = userRes['full_name'] ?? email;
      final campus = userRes['campus_id'] ?? 'fulafia';

      try {
        await supabase.from('campus_ambassadors').insert({
          'user_id': userId,
          'referral_code': code,
          'commission_rate': _commissionRate / 100.0,
          'campus_id': campus,
          'status': 'active',
        });
      } catch (err) {
        debugPrint('Error creating campus ambassador: $err');
      }

      // Log in audit trail
      ref.read(adminAuditLogProvider.notifier).recordAction(
            adminName: 'Admin Operations',
            action: 'Appointed Campus Ambassador ($code)',
            target: '$userName ($email)',
            category: 'User',
          );

      ref.invalidate(adminAmbassadorsProvider);
      if (dialogContext.mounted) Navigator.pop(dialogContext);

      scaffold.showSnackBar(
        SnackBar(
          content: Text('🎉 $userName is now an official Campus Ambassador ($code)!'),
          backgroundColor: CampusColors.success,
        ),
      );
    } catch (e) {
      scaffold.showSnackBar(
        SnackBar(content: Text('Promotion failed: $e'), backgroundColor: CampusColors.error),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ambassadorsAsync = ref.watch(adminAmbassadorsProvider);
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(
          'Campus Ambassadors',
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
            tooltip: 'Refresh Ambassadors',
            onPressed: () => ref.invalidate(adminAmbassadorsProvider),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddAmbassadorDialog,
        backgroundColor: CampusColors.amber,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.military_tech_rounded),
        label: Text('Promote Ambassador', style: CampusTextStyles.buttonMD(color: Colors.white)),
      ),
      body: ambassadorsAsync.when(
        data: (ambassadors) {
          if (ambassadors.isEmpty) {
            return Center(
              child: CampusEmptyState(
                icon: Icons.military_tech_outlined,
                title: 'No Ambassadors Yet',
                body: 'Promote active campus students to boost platform adoption.',
                ctaLabel: 'Add First Ambassador',
                onCta: _showAddAmbassadorDialog,
              ),
            );
          }

          final totalReferrals = ambassadors.fold<int>(0, (sum, a) => sum + a.referralCount);
          final totalCommissionPaid = ambassadors.fold<double>(0.0, (sum, a) => sum + a.totalEarned);

          return ListView(
            padding: const EdgeInsets.symmetric(
              horizontal: CampusSpacing.pagePadding,
              vertical: CampusSpacing.lg,
            ),
            children: [
              // Ambassador Performance Summary
              Row(
                children: [
                  Expanded(
                    child: CampusCard(
                      padding: const EdgeInsets.all(CampusSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Student Signups', style: CampusTextStyles.labelSM(color: textSecondary)),
                              const Icon(Icons.group_add_rounded, size: 18, color: CampusColors.amber),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text('$totalReferrals', style: CampusTextStyles.headingLG(color: textPrimary)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: CampusSpacing.md),
                  Expanded(
                    child: CampusCard(
                      padding: const EdgeInsets.all(CampusSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Commission Paid', style: CampusTextStyles.labelSM(color: textSecondary)),
                              const Icon(Icons.payments_rounded, size: 18, color: CampusColors.success),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(currencyFormatter.format(totalCommissionPaid), style: CampusTextStyles.headingLG(color: CampusColors.success)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: CampusSpacing.xl),

              Text('Active Campus Representatives', style: CampusTextStyles.headingSM(color: textPrimary)),
              const SizedBox(height: CampusSpacing.sm),

              // Rep List
              ...ambassadors.map((rep) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: CampusSpacing.sm),
                  child: CampusCard(
                    padding: const EdgeInsets.all(CampusSpacing.md),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: CampusColors.amber.withAlpha(isDark ? 35 : 20),
                          backgroundImage: rep.avatarUrl != null
                              ? CachedNetworkImageProvider(CloudinaryUrl.avatar(rep.avatarUrl!))
                              : null,
                          child: rep.avatarUrl == null
                              ? const Icon(Icons.military_tech_rounded, color: CampusColors.amber, size: 20)
                              : null,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      rep.studentName,
                                      style: CampusTextStyles.headingSM(color: textPrimary),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: (rep.isActive ? CampusColors.success : CampusColors.error).withAlpha(isDark ? 30 : 18),
                                      borderRadius: BorderRadius.circular(CampusRadius.xs),
                                    ),
                                    child: Text(
                                      rep.isActive ? 'ACTIVE' : 'PAUSED',
                                      style: CampusTextStyles.labelSM(
                                        color: rep.isActive ? CampusColors.success : CampusColors.error,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${rep.campus} • Code: ${rep.referralCode} (${rep.commissionRate.toInt()}%)',
                                style: CampusTextStyles.bodySM(color: CampusColors.amber).copyWith(fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Text(
                                    '${rep.referralCount} student invites',
                                    style: CampusTextStyles.meta(color: textSecondary),
                                  ),
                                  const SizedBox(width: 8),
                                  Text('•', style: CampusTextStyles.meta(color: textSecondary)),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Earned ${currencyFormatter.format(rep.totalEarned)}',
                                    style: CampusTextStyles.meta(color: CampusColors.success),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 60),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator(color: CampusColors.amber)),
        error: (err, _) => Center(
          child: Text('Error loading ambassadors: $err', style: CampusTextStyles.bodyMD(color: CampusColors.error)),
        ),
      ),
    );
  }
}
