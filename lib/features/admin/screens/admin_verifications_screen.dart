import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/utils/cloudinary_url_helper.dart';
import 'package:plaza/core/services/resend_service.dart';
import 'package:plaza/shared/widgets/campus_card.dart';
import 'package:plaza/shared/widgets/campus_empty_state.dart';
import '../providers/admin_provider.dart';
import '../providers/admin_campus_provider.dart';
import '../../auth/models/user_profile.dart';
import '../../verification/repositories/verification_repository.dart';

/// Plaza Admin Portal — Trust & Identity Verification Command Center
///
/// Features:
/// - 4 KPI metrics strip (Pending, Verified, Rejected, Total)
/// - Interactive pipeline tabs (Pending, Verified, Rejected, All)
/// - Search by student name, email, matric number, or department
/// - Role and Campus filtering
/// - Review dialog: every photo with zoom and rotation, warnings, then the decision
/// - Coordinated atomic database updates via admin_set_kyc_status RPC
/// - Automated Resend verification email notifications (noreply@plazapro.shop)
/// - Action to Revoke verification for fraudulent accounts
class AdminVerificationsScreen extends ConsumerStatefulWidget {
  const AdminVerificationsScreen({super.key});

  @override
  ConsumerState<AdminVerificationsScreen> createState() => _AdminVerificationsScreenState();
}

class _AdminVerificationsScreenState extends ConsumerState<AdminVerificationsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedRole = 'all';

  final List<String> _statusTabs = const ['pending', 'verified', 'rejected', 'all'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(_onTabChanged);
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    final status = _statusTabs[_tabController.index];
    ref.read(adminVerificationsFilterProvider.notifier).state = ref
        .read(adminVerificationsFilterProvider)
        .copyWith(status: status, page: 0);
  }

  void _updateFilter({String? role, String? search}) {
    if (role != null) _selectedRole = role;
    if (search != null) _searchQuery = search;

    ref.read(adminVerificationsFilterProvider.notifier).state = ref
        .read(adminVerificationsFilterProvider)
        .copyWith(
          role: _selectedRole,
          search: _searchQuery,
          page: 0,
        );
  }

  void _refreshAll() {
    HapticFeedback.lightImpact();
    ref.invalidate(adminVerificationsCountsProvider);
    ref.invalidate(adminVerificationsListProvider);
    ref.invalidate(pendingVerificationsProvider);
    ref.invalidate(adminStatsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    ref.listen(adminCampusProvider, (_, _) => _updateFilter());
    final verificationsAsync = ref.watch(adminVerificationsListProvider);
    final countsAsync = ref.watch(adminVerificationsCountsProvider);

    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final surface = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(
          'Identity Verifications & KYC',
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
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: textPrimary),
            tooltip: 'Refresh Queue',
            onPressed: _refreshAll,
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: border)),
            ),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              indicatorColor: CampusColors.amber,
              indicatorWeight: 3,
              labelColor: CampusColors.amber,
              unselectedLabelColor: textSecondary,
              labelStyle: CampusTextStyles.labelMD(color: CampusColors.amber).copyWith(fontWeight: FontWeight.w700),
              unselectedLabelStyle: CampusTextStyles.labelMD(color: textSecondary),
              tabAlignment: TabAlignment.start,
              tabs: [
                _buildTabWithBadge('Pending Review', countsAsync.value?['pending'] ?? 0, CampusColors.amber),
                _buildTabWithBadge('Verified Active', countsAsync.value?['verified'] ?? 0, CampusColors.success),
                _buildTabWithBadge('Rejected History', countsAsync.value?['rejected'] ?? 0, CampusColors.error),
                _buildTabWithBadge('All Submissions', countsAsync.value?['total'] ?? 0, CampusColors.info),
              ],
            ),
          ),
        ),
      ),
      body: RefreshIndicator(
        color: CampusColors.amber,
        onRefresh: () async {
          _refreshAll();
          await ref.read(adminVerificationsListProvider.future);
        },
        child: CustomScrollView(
          slivers: [
            // ── 1. KPI Statistics Strip ──
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(CampusSpacing.pagePadding, 16, CampusSpacing.pagePadding, 8),
                child: countsAsync.when(
                  data: (counts) => _buildKpiGrid(counts, isDark),
                  loading: () => const SizedBox(height: 72, child: Center(child: CircularProgressIndicator(color: CampusColors.amber, strokeWidth: 2))),
                  error: (_, __) => const SizedBox.shrink(),
                ),
              ),
            ),

            // ── 2. Filter & Search Toolbar ──
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.pagePadding, vertical: 8),
                child: _buildFilterBar(surface, border, textPrimary, textSecondary, isDark),
              ),
            ),

            // ── 3. List of Verification Applications ──
            verificationsAsync.when(
              data: (users) {
                if (users.isEmpty) {
                  return SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: CampusEmptyState(
                        icon: Icons.verified_user_outlined,
                        title: _searchQuery.isNotEmpty ? 'No Matching Records' : 'Queue Empty',
                        body: _searchQuery.isNotEmpty
                            ? 'No verifications found matching "$_searchQuery". Try clearing your search filters.'
                            : 'No identity verifications in this status tab.',
                        ctaLabel: _searchQuery.isNotEmpty ? 'Clear Search' : 'Refresh Queue',
                        onCta: () {
                          if (_searchQuery.isNotEmpty) {
                            _searchController.clear();
                            _updateFilter(search: '');
                          } else {
                            _refreshAll();
                          }
                        },
                      ),
                    ),
                  );
                }

                return SliverPadding(
                  padding: const EdgeInsets.all(CampusSpacing.pagePadding),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final user = users[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: CampusSpacing.lg),
                          child: _buildVerificationCard(user, isDark, textPrimary, textSecondary, border),
                        );
                      },
                      childCount: users.length,
                    ),
                  ),
                );
              },
              loading: () => const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator(color: CampusColors.amber)),
              ),
              error: (err, _) => SliverFillRemaining(
                child: Center(
                  child: Text(
                    'Failed to load verifications: $err',
                    style: CampusTextStyles.bodyMD(color: CampusColors.error),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabWithBadge(String title, int count, Color badgeColor) {
    return Tab(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title),
          if (count > 0) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: badgeColor.withAlpha(40),
                borderRadius: BorderRadius.circular(CampusRadius.full),
                border: Border.all(color: badgeColor.withAlpha(120), width: 1),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: badgeColor,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildKpiGrid(Map<String, int> counts, bool isDark) {
    final pending = counts['pending'] ?? 0;
    final verified = counts['verified'] ?? 0;
    final rejected = counts['rejected'] ?? 0;
    final total = counts['total'] ?? 0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 680;
        final countCards = [
          _buildKpiCard('Pending Review', pending, Icons.hourglass_top_rounded, CampusColors.amber, isDark, () {
            _tabController.animateTo(0);
          }),
          _buildKpiCard('Verified Members', verified, Icons.verified_rounded, CampusColors.success, isDark, () {
            _tabController.animateTo(1);
          }),
          _buildKpiCard('Rejected Records', rejected, Icons.cancel_outlined, CampusColors.error, isDark, () {
            _tabController.animateTo(2);
          }),
          _buildKpiCard('Total Profiles', total, Icons.shield_outlined, const Color(0xFF6366F1), isDark, () {
            _tabController.animateTo(3);
          }),
        ];

        if (isWide) {
          return Row(
            children: countCards.map((c) => Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: c))).toList(),
          );
        } else {
          return Column(
            children: [
              Row(children: [Expanded(child: countCards[0]), const SizedBox(width: 8), Expanded(child: countCards[1])]),
              const SizedBox(height: 8),
              Row(children: [Expanded(child: countCards[2]), const SizedBox(width: 8), Expanded(child: countCards[3])]),
            ],
          );
        }
      },
    );
  }

  Widget _buildKpiCard(String label, int value, IconData icon, Color color, bool isDark, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(CampusRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: color.withAlpha(isDark ? 22 : 14),
          borderRadius: BorderRadius.circular(CampusRadius.md),
          border: Border.all(color: color.withAlpha(isDark ? 60 : 40)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withAlpha(isDark ? 40 : 25),
                borderRadius: BorderRadius.circular(CampusRadius.sm),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$value',
                    style: GoogleFonts.jetBrainsMono(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
                    ),
                  ),
                  Text(
                    label,
                    style: CampusTextStyles.labelSM(
                      color: isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterBar(Color surface, Color border, Color textPrimary, Color textSecondary, bool isDark) {
    return Column(
      children: [
        // Search Input
        Container(
          height: 46,
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(CampusRadius.md),
            border: Border.all(color: border),
          ),
          child: TextField(
            controller: _searchController,
            style: CampusTextStyles.bodyMD(color: textPrimary),
            decoration: InputDecoration(
              hintText: 'Search by student name, email, matric number, or department...',
              hintStyle: CampusTextStyles.bodySM(color: textSecondary),
              prefixIcon: const Icon(Icons.search_rounded, size: 20, color: CampusColors.amber),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        _updateFilter(search: '');
                      },
                    )
                  : null,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
            onChanged: (val) => _updateFilter(search: val.trim()),
          ),
        ),
        const SizedBox(height: 8),

        // Quick Role & Filter Chips Row
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildFilterChip('All Roles', _selectedRole == 'all', () => _updateFilter(role: 'all'), isDark, border, textPrimary, textSecondary),
              const SizedBox(width: 8),
              _buildFilterChip('Students Only', _selectedRole == 'student', () => _updateFilter(role: 'student'), isDark, border, textPrimary, textSecondary),
              const SizedBox(width: 8),
              _buildFilterChip('Landlords & Vendors', _selectedRole == 'landlord', () => _updateFilter(role: 'landlord'), isDark, border, textPrimary, textSecondary),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String label, bool isSelected, VoidCallback onTap, bool isDark, Color border, Color textPrimary, Color textSecondary) {
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      borderRadius: BorderRadius.circular(CampusRadius.full),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? CampusColors.amber.withAlpha(isDark ? 45 : 30)
              : (isDark ? CampusColors.surfaceDark : CampusColors.surface),
          borderRadius: BorderRadius.circular(CampusRadius.full),
          border: Border.all(
            color: isSelected ? CampusColors.amber : border,
          ),
        ),
        child: Text(
          label,
          style: CampusTextStyles.labelSM(
            color: isSelected ? CampusColors.amber : textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildVerificationCard(UserProfile user, bool isDark, Color textPrimary, Color textSecondary, Color border) {
    final status = user.verificationStatus.toLowerCase();
    final isPending = status == 'pending';
    final isVerified = status == 'verified' || status == 'approved' || user.isVerified;
    final isRejected = status == 'rejected';

    final hasId = user.studentIdUrl != null && user.studentIdUrl!.isNotEmpty;
    final hasSelfie = user.selfieWithIdUrl != null && user.selfieWithIdUrl!.isNotEmpty;
    final hasNin = user.ninUrl != null && user.ninUrl!.isNotEmpty;
    final hasProperty = user.propertyDocUrl != null && user.propertyDocUrl!.isNotEmpty;
    final hasDocs = hasId || hasSelfie || hasNin || hasProperty;

    return CampusCard(
      accentTop: isPending,
      padding: const EdgeInsets.all(CampusSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── User Identity Row ──
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: CampusColors.amber.withAlpha(isDark ? 35 : 25),
                backgroundImage: user.avatarUrl != null
                    ? CachedNetworkImageProvider(CloudinaryUrl.avatar(user.avatarUrl!))
                    : null,
                child: user.avatarUrl == null
                    ? const Icon(Icons.person_rounded, color: CampusColors.amber, size: 28)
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
                            user.fullName ?? 'Campus Member',
                            style: CampusTextStyles.headingMD(color: textPrimary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        _buildStatusBadge(status, isDark),
                      ],
                    ),
                    const SizedBox(height: 3),
                    if (user.email != null)
                      Text(
                        user.email!,
                        style: CampusTextStyles.bodySM(color: textSecondary),
                      ),
                    const SizedBox(height: 8),

                    // Role, Department & Campus Tags
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _BadgeChip(
                          label: (user.role ?? 'STUDENT').toUpperCase(),
                          bgColor: CampusColors.amber.withAlpha(25),
                          textColor: CampusColors.amber,
                        ),
                        if (user.matricNumber != null && user.matricNumber!.isNotEmpty)
                          _BadgeChip(
                            label: 'Matric: ${user.matricNumber}',
                            bgColor: CampusColors.info.withAlpha(25),
                            textColor: CampusColors.info,
                          ),
                        if (user.department != null && user.department!.isNotEmpty)
                          _BadgeChip(
                            label: '${user.department} ${user.level != null ? "(${user.level})" : ""}',
                            bgColor: const Color(0xFF8B5CF6).withAlpha(25),
                            textColor: const Color(0xFF8B5CF6),
                          ),
                        _BadgeChip(
                          label: 'Campus: ${user.campusId?.toUpperCase() ?? "FULAFIA"}',
                          bgColor: CampusColors.success.withAlpha(25),
                          textColor: CampusColors.success,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          // ── Previous Rejection Reason Callout (if rejected) ──
          if (isRejected && user.rejectionReason != null && user.rejectionReason!.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: CampusColors.error.withAlpha(isDark ? 25 : 15),
                borderRadius: BorderRadius.circular(CampusRadius.sm),
                border: Border.all(color: CampusColors.error.withAlpha(70)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline_rounded, color: CampusColors.error, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Rejection Reason: ${user.rejectionReason}',
                      style: CampusTextStyles.bodySM(color: CampusColors.error),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: CampusSpacing.lg),

          // ── Submitted Credentials Header & Comparator Button ──
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Documents',
                style: CampusTextStyles.labelMD(color: textSecondary),
              ),
            ],
          ),
          const SizedBox(height: CampusSpacing.sm),

          // Document Items
          if (hasId)
            _DocPreviewTile(
              title: 'Student ID card',
              url: user.studentIdUrl!,
              icon: Icons.badge_outlined,
              user: user,
            ),
          if (hasSelfie)
            _DocPreviewTile(
              title: 'Selfie holding the ID',
              url: user.selfieWithIdUrl!,
              icon: Icons.face_retouching_natural_rounded,
              user: user,
            ),
          if (hasNin)
            _DocPreviewTile(
              title: 'NIN slip or national ID',
              url: user.ninUrl!,
              icon: Icons.credit_card_outlined,
              user: user,
            ),
          if (hasProperty)
            _DocPreviewTile(
              title: 'Proof of property',
              url: user.propertyDocUrl!,
              icon: Icons.home_work_outlined,
              user: user,
            ),
          if (!hasDocs)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No photos. They were deleted or never sent.',
                style: CampusTextStyles.bodySM(color: textSecondary),
              ),
            ),

          const SizedBox(height: CampusSpacing.lg),

          // ── Actions Bar ──
          if (isPending) ...[
            ElevatedButton.icon(
              onPressed: () => _openReview(user),
              style: ElevatedButton.styleFrom(
                backgroundColor: CampusColors.amber,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 12),
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
              ),
              icon: const Icon(Icons.fact_check_outlined, size: 18),
              label: Text('Review documents', style: CampusTextStyles.buttonMD(color: Colors.black)),
            ),
          ] else if (isVerified) ...[
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                    decoration: BoxDecoration(
                      color: CampusColors.success.withAlpha(isDark ? 30 : 20),
                      borderRadius: BorderRadius.circular(CampusRadius.md),
                      border: Border.all(color: CampusColors.success.withAlpha(60)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.check_circle_rounded, color: CampusColors.success, size: 16),
                        const SizedBox(width: 8),
                        Text('Officially Verified Plaza Member', style: CampusTextStyles.labelMD(color: CampusColors.success)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton(
                  onPressed: () => _showRevokeDialog(user),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: CampusColors.error,
                    side: const BorderSide(color: CampusColors.error),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
                  ),
                  child: const Text('Revoke Badge'),
                ),
              ],
            ),
          ] else if (isRejected) ...[
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: hasDocs ? () => _openReview(user) : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: CampusColors.amber,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text('Look at the documents again', style: CampusTextStyles.buttonMD(color: Colors.black)),
                  ),
                ),
              ],
            ),
          ],
          if (!isPending && hasDocs) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _confirmDeletePhotos(user),
                style: TextButton.styleFrom(foregroundColor: CampusColors.error),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Delete ID photos'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// The photos are only needed for the decision, so they don't have to be kept.
  Future<void> _confirmDeletePhotos(UserProfile user) async {
    final messenger = ScaffoldMessenger.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete ID photos?'),
        content: Text("This deletes every ID photo ${user.fullName ?? 'this person'} uploaded. It can't be undone. Your decision stays."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: CampusColors.error),
            child: const Text('Delete photos'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await ref.read(adminRepositoryProvider).deleteKycDocuments(user.id);
      messenger.showSnackBar(const SnackBar(content: Text('ID photos deleted.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(_why(e)), backgroundColor: CampusColors.error));
    }
    if (mounted) _refreshAll();
  }

  /// The database explains refusals in plain words.
  static String _why(Object e) => e is PostgrestException ? e.message : "That didn't work. Please try again.";

  Widget _buildStatusBadge(String status, bool isDark) {
    Color color;
    String label;

    switch (status) {
      case 'verified':
      case 'approved':
        color = CampusColors.success;
        label = 'VERIFIED';
        break;
      case 'rejected':
        color = CampusColors.error;
        label = 'REJECTED';
        break;
      case 'pending':
        color = CampusColors.amber;
        label = 'PENDING REVIEW';
        break;
      default:
        color = CampusColors.textSecondary;
        label = 'UNVERIFIED';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(isDark ? 40 : 25),
        borderRadius: BorderRadius.circular(CampusRadius.full),
        border: Border.all(color: color.withAlpha(90)),
      ),
      child: Text(
        label,
        style: CampusTextStyles.labelSM(color: color),
      ),
    );
  }

  // ── Approval Handler ──
  Future<void> _handleApprove(UserProfile user, {String? kind, String? seenSubmittedAt}) async {
    final scaffoldMsg = ScaffoldMessenger.of(context);
    try {
      HapticFeedback.mediumImpact();
      await ref.read(adminRepositoryProvider).updateVerificationStatus(user.id, 'verified', seenSubmittedAt: seenSubmittedAt);

      // Award verified badge in user_achievements
      final badgeId = kind == 'host' || (kind == null && (user.role == 'landlord' || user.role == 'vendor'))
          ? 'verified_vendor'
          : 'verified_student';
      try {
        await Supabase.instance.client.from('user_achievements').upsert({
          'user_id': user.id,
          'badge_id': badgeId,
        }, onConflict: 'user_id, badge_id');
      } catch (_) {}

      // Trigger Resend Verification Approval Email (noreply@plazapro.shop)
      if (user.email != null && user.email!.isNotEmpty) {
        try {
          await ResendService.sendVerificationStatusEmail(
            toEmail: user.email!,
            name: user.fullName ?? 'Campus Member',
            isApproved: true,
            role: user.role,
          );
        } catch (_) {}
      }

      _refreshAll();
      scaffoldMsg.showSnackBar(
        SnackBar(
          content: Text('${user.fullName ?? "This person"} is now verified.'),
          backgroundColor: CampusColors.success,
        ),
      );
    } catch (e) {
      scaffoldMsg.showSnackBar(
        SnackBar(content: Text(_why(e)), backgroundColor: CampusColors.error),
      );
    }
  }

  // ── Reject Dialog ──
  void _showRejectDialog(UserProfile user, {String? seenSubmittedAt}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _RejectVerificationSheet(
        user: user,
        onConfirm: (reason) async {
          Navigator.pop(ctx);
          final scaffoldMsg = ScaffoldMessenger.of(context);
          try {
            HapticFeedback.heavyImpact();
            await ref.read(adminRepositoryProvider).updateVerificationStatus(user.id, 'rejected', reason: reason, seenSubmittedAt: seenSubmittedAt);

            if (user.email != null && user.email!.isNotEmpty) {
              try {
                await ResendService.sendVerificationStatusEmail(
                  toEmail: user.email!,
                  name: user.fullName ?? 'Campus Member',
                  isApproved: false,
                  rejectionReason: reason,
                  role: user.role,
                );
              } catch (_) {}
            }

            _refreshAll();
            scaffoldMsg.showSnackBar(
              SnackBar(
                content: Text('Refused. They can see the reason and try again.'),
                backgroundColor: CampusColors.amber,
              ),
            );
          } catch (e) {
            scaffoldMsg.showSnackBar(
              SnackBar(content: Text(_why(e)), backgroundColor: CampusColors.error),
            );
          }
        },
      ),
    );
  }

  // ── Revoke Dialog ──
  void _showRevokeDialog(UserProfile user) {
    final reasonController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).brightness == Brightness.dark ? CampusColors.surfaceDark : CampusColors.surface,
        title: const Text('Revoke Verification Badge'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Are you sure you want to revoke verification for ${user.fullName ?? "this user"}? They lose the badge on their profile and lodges, and get a notice with your reason.'),
            const SizedBox(height: 14),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'Reason (they will see this)',
                hintText: 'e.g. Fraudulent activity, disciplinary flag',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: CampusColors.error),
            onPressed: () async {
              if (reasonController.text.trim().isEmpty) return;
              Navigator.pop(ctx);
              final scaffoldMsg = ScaffoldMessenger.of(context);
              try {
                await ref.read(adminRepositoryProvider).revokeVerification(user.id, reasonController.text.trim());
                _refreshAll();
                scaffoldMsg.showSnackBar(
                  const SnackBar(content: Text('Verification revoked.'), backgroundColor: CampusColors.error),
                );
              } catch (e) {
                scaffoldMsg.showSnackBar(
                  SnackBar(content: Text(_why(e)), backgroundColor: CampusColors.error),
                );
              }
            },
            child: const Text('Confirm Revocation', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _openReview(UserProfile user) {
    showDialog(
      context: context,
      builder: (ctx) => _KycReviewDialog(
        user: user,
        onApprove: (kind, seen) {
          Navigator.pop(ctx);
          _handleApprove(user, kind: kind, seenSubmittedAt: seen);
        },
        onReject: (seen) {
          Navigator.pop(ctx);
          _showRejectDialog(user, seenSubmittedAt: seen);
        },
      ),
    );
  }
}

// ── Review: every photo side by side, what to check, then the decision ─────────
class _KycReviewDialog extends ConsumerStatefulWidget {
  final UserProfile user;
  final void Function(String? kind, String? seenSubmittedAt) onApprove;
  final void Function(String? seenSubmittedAt) onReject;

  const _KycReviewDialog({required this.user, required this.onApprove, required this.onReject});

  @override
  ConsumerState<_KycReviewDialog> createState() => _KycReviewDialogState();
}

class _KycReviewDialogState extends ConsumerState<_KycReviewDialog> {
  final _turns = <String, int>{};
  List<({String title, String url})> _docs = const [];
  Map<String, dynamic>? _review;
  bool _loading = true, _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => (_loading = true, _failed = false));
    try {
      final found = await ref.read(adminRepositoryProvider).getKycForReview(widget.user.id);
      final files = ref.read(verificationRepositoryProvider);
      final docs = <({String title, String url})>[];
      for (final (column, title) in const [
        ('student_id_url', 'Student ID card'),
        ('nin_url', 'NIN slip or national ID'),
        ('selfie_with_id_url', 'Selfie holding the ID'),
        ('property_doc_url', 'Proof of property'),
      ]) {
        final link = found.kyc?[column] as String?;
        if (link != null && link.isNotEmpty) docs.add((title: title, url: await files.getSignedDocumentUrl(link)));
      }
      if (mounted) setState(() => (_docs = docs, _review = found.review, _loading = false));
    } catch (_) {
      if (mounted) setState(() => (_loading = false, _failed = true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final line = isDark ? CampusColors.borderDark : CampusColors.border;
    final kind = _review?['kind'] as String?;
    final seen = _review?['submitted_at'] as String?;
    final warnings = [for (final w in _review?['warnings'] as List? ?? const []) '$w'];
    final matric = widget.user.matricNumber;
    final ready = !_loading && !_failed && _docs.isNotEmpty;

    return Dialog(
      backgroundColor: isDark ? const Color(0xFF141210) : Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.xl)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1080, maxHeight: 780),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.user.fullName ?? 'No name', style: CampusTextStyles.headingMD(color: textPrimary), maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(
                    [
                      switch (kind) { 'student' => 'Student', 'resident' => 'Not a student', 'host' => 'Rents out rooms', _ => 'ID check' },
                      if (matric != null && matric.isNotEmpty && kind != 'host' && kind != 'resident') 'Matric $matric',
                    ].join(' · '),
                    style: CampusTextStyles.bodySM(color: textSecondary),
                  ),
                ]),
              ),
              IconButton(tooltip: 'Close', icon: const Icon(Icons.close_rounded, size: 22), onPressed: () => Navigator.pop(context)),
            ]),
          ),
          for (final w in warnings)
            Container(
              width: double.infinity,
              color: CampusColors.error.withAlpha(isDark ? 40 : 20),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(children: [
                const Icon(Icons.warning_amber_rounded, size: 18, color: CampusColors.error),
                const SizedBox(width: 8),
                Expanded(child: Text(w, style: CampusTextStyles.bodySM(color: textPrimary))),
              ]),
            ),
          Divider(height: 1, color: line),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: CampusColors.amber))
                : _failed
                    ? Center(child: TextButton(onPressed: _load, child: const Text("Couldn't load the documents. Try again")))
                    : _docs.isEmpty
                        ? Center(child: Text('No photos to review.', style: CampusTextStyles.bodySM(color: textSecondary)))
                        : LayoutBuilder(builder: (context, box) {
                            final panes = [
                              for (final d in _docs)
                                _buildDocViewerPane(
                                  title: d.title,
                                  url: d.url,
                                  rotation: _turns[d.title] ?? 0,
                                  onRotate: () => setState(() => _turns[d.title] = ((_turns[d.title] ?? 0) + 1) % 4),
                                  isDark: isDark,
                                  textPrimary: textPrimary,
                                ),
                            ];
                            if (box.maxWidth >= 640) {
                              return Row(children: [
                                for (final (i, p) in panes.indexed) ...[if (i > 0) VerticalDivider(width: 1, color: line), Expanded(child: p)],
                              ]);
                            }
                            return ListView(children: [for (final p in panes) SizedBox(height: 320, child: p)]);
                          }),
          ),
          Divider(height: 1, color: line),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(
                'Approve only if the ID is clear and in date, the name matches the profile'
                '${kind == 'host' ? ' and the property document' : ''}, and nothing looks edited.'
                '${_docs.any((d) => d.title.startsWith('Selfie')) ? ' The face in the selfie must match the ID.' : ''}',
                style: CampusTextStyles.bodySM(color: textSecondary),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: ready ? () => widget.onReject(seen) : null,
                    style: OutlinedButton.styleFrom(foregroundColor: CampusColors.error, padding: const EdgeInsets.symmetric(vertical: 12)),
                    child: const Text('Refuse'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: ready ? () => widget.onApprove(kind, seen) : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: CampusColors.success,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text('Approve'),
                  ),
                ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _buildDocViewerPane({
    required String title,
    required String? url,
    required int rotation,
    required VoidCallback onRotate,
    required bool isDark,
    required Color textPrimary,
  }) {
    return Column(
      children: [
        // Pane Header & Rotation Toolbar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          color: isDark ? const Color(0xFF1C1917) : const Color(0xFFF5F5F4),
          child: Row(
            children: [
              Expanded(child: Text(title, style: CampusTextStyles.labelMD(color: textPrimary), overflow: TextOverflow.ellipsis)),
              IconButton(
                icon: const Icon(Icons.rotate_right_rounded, size: 20),
                tooltip: 'Rotate 90° Clockwise',
                onPressed: onRotate,
              ),
              if (url != null)
                IconButton(
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  tooltip: 'Open Full Resolution',
                  onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
                ),
            ],
          ),
        ),

        // Interactive Image
        Expanded(
          child: Container(
            color: Colors.black.withAlpha(isDark ? 80 : 30),
            child: url == null
                ? Center(child: Text('No image attached', style: CampusTextStyles.bodySM(color: CampusColors.textSecondary)))
                : InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 5.0,
                    child: Center(
                      child: Transform.rotate(
                        angle: rotation * (math.pi / 2),
                        child: Image.network(
                          url,
                          fit: BoxFit.contain,
                          loadingBuilder: (ctx, child, progress) {
                            if (progress == null) return child;
                            return const Center(
                              child: CircularProgressIndicator(color: CampusColors.amber, strokeWidth: 2),
                            );
                          },
                          errorBuilder: (ctx, err, stack) => Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.broken_image_rounded, color: CampusColors.error, size: 36),
                                const SizedBox(height: 8),
                                Text('Unable to load document image', style: CampusTextStyles.bodySM(color: CampusColors.textSecondary)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

// ── Rejection Sheet ────────────────────────────────────────────────────────────
class _RejectVerificationSheet extends StatefulWidget {
  final UserProfile user;
  final ValueChanged<String> onConfirm;

  const _RejectVerificationSheet({
    required this.user,
    required this.onConfirm,
  });

  @override
  State<_RejectVerificationSheet> createState() => _RejectVerificationSheetState();
}

class _RejectVerificationSheetState extends State<_RejectVerificationSheet> {
  final _controller = TextEditingController();
  String? _selectedChip;

  final _quickChips = const [
    'Blurry or unreadable photo',
    'ID card expired / Invalid session',
    'Name on ID does not match account name',
    'Face in selfie does not match ID photo',
    'Incomplete document (missing reverse or seal)',
    'Counterfeit / Altered credential suspected',
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _selectChip(String chip) {
    setState(() {
      _selectedChip = chip;
      _controller.text = chip;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    return Container(
      padding: EdgeInsets.only(
        left: CampusSpacing.pagePadding,
        right: CampusSpacing.pagePadding,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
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
              Text(
                'Reject Verification Application',
                style: CampusTextStyles.headingLG(color: textPrimary),
              ),
              IconButton(
                icon: Icon(Icons.close_rounded, color: textSecondary, size: 22),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Select a rejection reason or provide custom advice for ${widget.user.fullName ?? "the applicant"}. An automated guidance email will be dispatched via Resend.',
            style: CampusTextStyles.bodySM(color: textSecondary),
          ),
          const SizedBox(height: CampusSpacing.lg),

          // Quick-Chips
          Text(
            'QUICK REJECTION REASONS',
            style: CampusTextStyles.labelSM(color: CampusColors.amber),
          ),
          const SizedBox(height: CampusSpacing.sm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _quickChips.map((chip) {
              final isSelected = _selectedChip == chip;
              return InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  _selectChip(chip);
                },
                borderRadius: BorderRadius.circular(CampusRadius.full),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? CampusColors.error.withAlpha(isDark ? 50 : 30)
                        : (isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant),
                    borderRadius: BorderRadius.circular(CampusRadius.full),
                    border: Border.all(
                      color: isSelected ? CampusColors.error : border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isSelected) ...[
                        const Icon(Icons.check_circle_rounded, size: 14, color: CampusColors.error),
                        const SizedBox(width: 5),
                      ],
                      Text(
                        chip,
                        style: CampusTextStyles.labelMD(
                          color: isSelected ? CampusColors.error : textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: CampusSpacing.lg),

          // Text Field
          TextField(
            controller: _controller,
            maxLines: 3,
            style: CampusTextStyles.bodyMD(color: textPrimary),
            decoration: InputDecoration(
              labelText: 'Advice / Instructions Dispatched to Applicant',
              labelStyle: CampusTextStyles.bodySM(color: textSecondary),
              hintText: 'e.g., Please take a photo in bright daylight. Ensure all text and matriculation numbers are clearly legible.',
              hintStyle: CampusTextStyles.bodySM(color: textSecondary.withAlpha(120)),
              filled: true,
              fillColor: isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(CampusRadius.md),
                borderSide: BorderSide(color: border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(CampusRadius.md),
                borderSide: BorderSide(color: border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(CampusRadius.md),
                borderSide: const BorderSide(color: CampusColors.amber, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: CampusSpacing.xl),

          // Action Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: BorderSide(color: border),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
                  ),
                  child: Text('Cancel', style: CampusTextStyles.buttonMD(color: textSecondary)),
                ),
              ),
              const SizedBox(width: CampusSpacing.md),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    final reason = _controller.text.trim();
                    if (reason.isEmpty) return;
                    widget.onConfirm(reason);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: CampusColors.error,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
                  ),
                  child: Text('Confirm Rejection', style: CampusTextStyles.buttonMD(color: Colors.white)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Document Preview Tile ───────────────────────────────────────────────────────
class _DocPreviewTile extends ConsumerStatefulWidget {
  final String title;
  final String url;
  final IconData icon;
  final UserProfile user;

  const _DocPreviewTile({
    required this.title,
    required this.url,
    required this.icon,
    required this.user,
  });

  @override
  ConsumerState<_DocPreviewTile> createState() => _DocPreviewTileState();
}

class _DocPreviewTileState extends ConsumerState<_DocPreviewTile> {
  int _rotation = 0;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    return Padding(
      padding: const EdgeInsets.only(bottom: CampusSpacing.sm),
      child: Material(
        color: isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant,
        borderRadius: BorderRadius.circular(CampusRadius.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(CampusRadius.md),
          onTap: () async {
            final signedUrl = await ref
                .read(verificationRepositoryProvider)
                .getSignedDocumentUrl(widget.url);
            if (!context.mounted) return;

            showDialog(
              context: context,
              builder: (dialogCtx) => StatefulBuilder(
                builder: (context, setModalState) {
                  return Dialog(
                    backgroundColor: Colors.transparent,
                    insetPadding: const EdgeInsets.all(CampusSpacing.md),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        InteractiveViewer(
                          minScale: 0.8,
                          maxScale: 4.0,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(CampusRadius.lg),
                            child: Transform.rotate(
                              angle: _rotation * (math.pi / 2),
                              child: Image.network(
                                signedUrl,
                                fit: BoxFit.contain,
                                width: double.infinity,
                                height: 480,
                                loadingBuilder: (ctx, child, progress) {
                                  if (progress == null) return child;
                                  return Container(
                                    color: isDark ? CampusColors.surfaceDark : Colors.white,
                                    height: 360,
                                    child: const Center(
                                      child: CircularProgressIndicator(color: CampusColors.amber, strokeWidth: 2),
                                    ),
                                  );
                                },
                                errorBuilder: (ctx, err, stack) => Container(
                                  color: isDark ? CampusColors.surfaceDark : Colors.white,
                                  height: 360,
                                  child: Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.broken_image_rounded, color: CampusColors.error, size: 36),
                                        const SizedBox(height: 8),
                                        Text('Unable to load document', style: CampusTextStyles.bodySM(color: textSecondary)),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Rotation button
                        Positioned(
                          top: 10,
                          left: 10,
                          child: IconButton(
                            icon: const Icon(Icons.rotate_right_rounded, color: Colors.white, size: 24),
                            style: IconButton.styleFrom(backgroundColor: Colors.black.withAlpha(160)),
                            tooltip: 'Rotate 90°',
                            onPressed: () {
                              setModalState(() {
                                _rotation = (_rotation + 1) % 4;
                              });
                            },
                          ),
                        ),
                        // External link button
                        Positioned(
                          top: 10,
                          right: 56,
                          child: IconButton(
                            icon: const Icon(Icons.open_in_new_rounded, color: Colors.white, size: 20),
                            style: IconButton.styleFrom(backgroundColor: Colors.black.withAlpha(160)),
                            tooltip: 'Open in new tab',
                            onPressed: () => launchUrl(Uri.parse(signedUrl), mode: LaunchMode.externalApplication),
                          ),
                        ),
                        // Close button
                        Positioned(
                          top: 10,
                          right: 10,
                          child: IconButton(
                            icon: const Icon(Icons.close_rounded, color: Colors.white, size: 24),
                            style: IconButton.styleFrom(backgroundColor: Colors.black.withAlpha(160)),
                            onPressed: () => Navigator.pop(dialogCtx),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(CampusRadius.md),
              border: Border.all(color: border),
            ),
            child: Row(
              children: [
                Icon(widget.icon, size: 22, color: CampusColors.amber),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.title,
                    style: CampusTextStyles.headingSM(color: textPrimary),
                  ),
                ),
                Text('Inspect', style: CampusTextStyles.labelSM(color: CampusColors.amber)),
                const SizedBox(width: 6),
                Icon(Icons.visibility_outlined, size: 18, color: textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Small Badge Chip ────────────────────────────────────────────────────────────
class _BadgeChip extends StatelessWidget {
  final String label;
  final Color bgColor;
  final Color textColor;

  const _BadgeChip({
    required this.label,
    required this.bgColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(CampusRadius.xs),
      ),
      child: Text(
        label,
        style: CampusTextStyles.labelSM(color: textColor),
      ),
    );
  }
}
