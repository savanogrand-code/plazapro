import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/campus_colors.dart';
import '../../../core/theme/campus_typography.dart';
import '../../../core/theme/campus_spacing.dart';
import '../../../core/utils/cloudinary_url_helper.dart';
import '../../../core/providers/campus_provider.dart';
import '../../../core/models/campus_model.dart';
import '../../../shared/widgets/campus_card.dart';
import '../../../shared/widgets/campus_empty_state.dart';
import '../../profile/models/campus_badge.dart';
import '../../profile/providers/achievement_provider.dart';
import '../providers/admin_audit_provider.dart';
import '../repositories/admin_repository.dart' show fetchKycByUser;

class AdminUsersFilter {
  final String query;
  final String role;
  final String campusId;
  final int page;
  final int pageSize;

  const AdminUsersFilter({
    this.query = '',
    this.role = 'all',
    this.campusId = 'all',
    this.page = 0,
    this.pageSize = 50,
  });

  AdminUsersFilter copyWith({
    String? query,
    String? role,
    String? campusId,
    int? page,
    int? pageSize,
  }) {
    return AdminUsersFilter(
      query: query ?? this.query,
      role: role ?? this.role,
      campusId: campusId ?? this.campusId,
      page: page ?? this.page,
      pageSize: pageSize ?? this.pageSize,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AdminUsersFilter &&
          runtimeType == other.runtimeType &&
          query == other.query &&
          role == other.role &&
          campusId == other.campusId &&
          page == other.page &&
          pageSize == other.pageSize;

  @override
  int get hashCode =>
      query.hashCode ^
      role.hashCode ^
      campusId.hashCode ^
      page.hashCode ^
      pageSize.hashCode;
}

final adminUsersFilterProvider = StateProvider.autoDispose<AdminUsersFilter>((ref) {
  return const AdminUsersFilter();
});

final adminUsersListProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final filter = ref.watch(adminUsersFilterProvider);
  final supabase = Supabase.instance.client;
  var req = supabase
      .rpc<List<Map<String, dynamic>>>('admin_profiles');

  if (filter.query.isNotEmpty) {
    req = req.or('full_name.ilike.%${filter.query}%,email.ilike.%${filter.query}%');
  }

  if (filter.role == 'suspended') {
    req = req.eq('is_suspended', true);
  } else if (filter.role == 'admin') {
    req = req.or('role.eq.admin,role.eq.super_admin,is_admin.eq.true');
  } else if (filter.role != 'all') {
    req = req.eq('role', filter.role);
  }

  if (filter.campusId != 'all') {
    req = req.eq('campus_id', filter.campusId);
  }

  final from = filter.page * filter.pageSize;
  final to = from + filter.pageSize - 1;

  final res = await req.order('created_at', ascending: false).range(from, to);
  final rows = List<Map<String, dynamic>>.from(res);
  final kyc = await fetchKycByUser(supabase, rows, columns: 'user_id, matric_number');
  return rows.map((item) {
    final map = Map<String, dynamic>.from(item)..['user_kyc'] = kyc[item['id']];
    final rawKyc = map['user_kyc'];
    if (rawKyc is Map && (map['matric_number'] == null || (map['matric_number'] as String).isEmpty)) {
      map['matric_number'] = rawKyc['matric_number'];
    } else if (rawKyc is List && rawKyc.isNotEmpty && rawKyc.first is Map && (map['matric_number'] == null || (map['matric_number'] as String).isEmpty)) {
      map['matric_number'] = (rawKyc.first as Map)['matric_number'];
    }
    return map;
  }).toList();
});

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> {
  String _searchQuery = '';
  String _selectedRoleFilter = 'all'; // 'all', 'student', 'landlord', 'admin', 'suspended'
  String _selectedCampusFilter = 'all'; // 'all' or campus_id
  int _page = 0;
  Timer? _debounceTimer;

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _applyFilter({int? page}) {
    if (page != null) _page = page;
    ref.read(adminUsersFilterProvider.notifier).state = AdminUsersFilter(
      query: _searchQuery,
      role: _selectedRoleFilter,
      campusId: _selectedCampusFilter,
      page: _page,
      pageSize: 50,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final usersState = ref.watch(adminUsersListProvider);
    final activeCampus = ref.watch(activeCampusProvider);

    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final surface = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(
          'Manage Campus Users',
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
            tooltip: 'Refresh Users',
            onPressed: () {
              HapticFeedback.lightImpact();
              ref.invalidate(adminUsersListProvider);
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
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
                  hintText: 'Search by student name, matric, or email...',
                  hintStyle: CampusTextStyles.bodySM(color: textSecondary),
                  prefixIcon: const Icon(Icons.search_rounded, size: 20, color: CampusColors.amber),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                onChanged: (val) {
                  _debounceTimer?.cancel();
                  _debounceTimer = Timer(const Duration(milliseconds: 350), () {
                    if (mounted) {
                      setState(() => _searchQuery = val.toLowerCase().trim());
                      _applyFilter(page: 0);
                    }
                  });
                },
              ),
            ),
          ),

          // Campus Filter Row
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.pagePadding, vertical: 4),
            child: Row(
              children: [
                _buildCampusChip('all', 'All Campuses'),
                const SizedBox(width: 6),
                _buildCampusChip(activeCampus.id, '${activeCampus.shortName} (Active)'),
                const SizedBox(width: 6),
                ...CampusModel.defaultCampuses
                    .where((c) => c.id != activeCampus.id)
                    .map((c) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: _buildCampusChip(c.id, c.shortName),
                        )),
              ],
            ),
          ),

          // Role Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.pagePadding, vertical: 4),
            child: Row(
              children: [
                _buildRoleFilterChip('all', 'All Roles'),
                const SizedBox(width: 8),
                _buildRoleFilterChip('student', 'Students'),
                const SizedBox(width: 8),
                _buildRoleFilterChip('landlord', 'Landlords'),
                const SizedBox(width: 8),
                _buildRoleFilterChip('admin', 'Admins'),
                const SizedBox(width: 8),
                _buildRoleFilterChip('suspended', 'Suspended'),
              ],
            ),
          ),
          const SizedBox(height: 6),

          // User List
          Expanded(
            child: usersState.when(
              data: (users) {
                final filtered = users.where((u) {
                  final name = (u['full_name'] ?? '').toString().toLowerCase();
                  final email = (u['email'] ?? '').toString().toLowerCase();
                  final matric = (u['matric_number'] ?? '').toString().toLowerCase();
                  final role = (u['role'] ?? '').toString().toLowerCase();
                  final campus = (u['campus_id'] ?? 'fulafia').toString().toLowerCase();
                  final isAdmin = u['is_admin'] == true || role == 'admin' || role == 'super_admin';
                  final isSuspended = u['is_suspended'] == true;

                  // Search filter
                  if (_searchQuery.isNotEmpty) {
                    final matches = name.contains(_searchQuery) ||
                        email.contains(_searchQuery) ||
                        matric.contains(_searchQuery) ||
                        role.contains(_searchQuery);
                    if (!matches) return false;
                  }

                  // Campus filter
                  if (_selectedCampusFilter != 'all' && campus != _selectedCampusFilter.toLowerCase()) {
                    return false;
                  }

                  // Role filter
                  switch (_selectedRoleFilter) {
                    case 'student':
                      return role == 'student';
                    case 'landlord':
                      return role == 'landlord' || role == 'both';
                    case 'admin':
                      return isAdmin;
                    case 'suspended':
                      return isSuspended;
                    default:
                      return true;
                  }
                }).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: CampusEmptyState(
                      icon: Icons.people_outline_rounded,
                      title: 'No Users Found',
                      body: 'No user accounts match your search and filter criteria.',
                      ctaLabel: 'Reset Filters',
                      onCta: () {
                        setState(() {
                          _searchQuery = '';
                          _selectedRoleFilter = 'all';
                          _selectedCampusFilter = 'all';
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
                  separatorBuilder: (context, index) => const SizedBox(height: CampusSpacing.sm),
                  itemBuilder: (context, index) {
                    final user = filtered[index];
                    final isSuspended = user['is_suspended'] == true;
                    final isVerified = user['is_verified'] == true || user['verification_status'] == 'verified';
                    final role = (user['role'] ?? 'student').toString().toLowerCase();
                    final isAdmin = user['is_admin'] == true || role == 'admin' || role == 'super_admin';
                    final campusId = (user['campus_id'] ?? 'fulafia').toString().toUpperCase();

                    return CampusCard(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        AdminUserActionSheet.show(context, ref, user);
                      },
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(
                        children: [
                          Stack(
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: isSuspended
                                    ? CampusColors.error.withAlpha(isDark ? 40 : 25)
                                    : (isAdmin
                                        ? const Color(0xFF8B5CF6).withAlpha(isDark ? 40 : 25)
                                        : CampusColors.amber.withAlpha(isDark ? 40 : 25)),
                                backgroundImage: user['avatar_url'] != null
                                    ? CachedNetworkImageProvider(CloudinaryUrl.avatar(user['avatar_url']))
                                    : null,
                                child: user['avatar_url'] == null
                                    ? Icon(
                                        isSuspended
                                            ? Icons.block_rounded
                                            : (isAdmin ? Icons.admin_panel_settings_rounded : Icons.person_rounded),
                                        color: isSuspended
                                            ? CampusColors.error
                                            : (isAdmin ? const Color(0xFF8B5CF6) : CampusColors.amber),
                                        size: 20,
                                      )
                                    : null,
                              ),
                              if (isVerified)
                                Positioned(
                                  bottom: 0,
                                  right: 0,
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: const BoxDecoration(
                                      color: CampusColors.success,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.check, color: Colors.white, size: 8),
                                  ),
                                ),
                            ],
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
                                        user['full_name'] ?? 'Campus User',
                                        style: CampusTextStyles.headingSM(color: textPrimary),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (isSuspended)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: CampusColors.error.withAlpha(isDark ? 40 : 25),
                                          borderRadius: BorderRadius.circular(CampusRadius.xs),
                                        ),
                                        child: Text(
                                          'SUSPENDED',
                                          style: CampusTextStyles.labelSM(color: CampusColors.error),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    Text(
                                      '${role.toUpperCase()} · $campusId',
                                      style: CampusTextStyles.meta(
                                        color: isAdmin ? const Color(0xFF8B5CF6) : textSecondary,
                                      ),
                                    ),
                                    if (user['matric_number'] != null && user['matric_number'].toString().isNotEmpty) ...[
                                      Text(' · ', style: CampusTextStyles.meta(color: textSecondary)),
                                      Text(
                                        user['matric_number'].toString(),
                                        style: CampusTextStyles.meta(color: textSecondary),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(Icons.more_vert_rounded, color: textSecondary, size: 18),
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
                child: Text('Error: $err', style: CampusTextStyles.bodyMD(color: CampusColors.error)),
              ),
            ),
          ),

          // Server-Side Pagination Controls
          Container(
            padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.pagePadding, vertical: 10),
            decoration: BoxDecoration(
              color: surface,
              border: Border(top: BorderSide(color: border)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                OutlinedButton.icon(
                  onPressed: _page > 0 ? () => _applyFilter(page: _page - 1) : null,
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 14),
                  label: const Text('Previous'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: textPrimary,
                    side: BorderSide(color: border),
                  ),
                ),
                Text(
                  'Page ${_page + 1}',
                  style: CampusTextStyles.labelMD(color: textSecondary),
                ),
                OutlinedButton.icon(
                  onPressed: () => _applyFilter(page: _page + 1),
                  icon: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
                  label: const Text('Next'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: textPrimary,
                    side: BorderSide(color: border),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCampusChip(String key, String label) {
    final isSelected = _selectedCampusFilter == key;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedCampusFilter = key);
        _applyFilter(page: 0);
      },
      borderRadius: BorderRadius.circular(CampusRadius.full),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected
              ? CampusColors.amber.withAlpha(isDark ? 45 : 30)
              : (isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant),
          borderRadius: BorderRadius.circular(CampusRadius.full),
          border: Border.all(
            color: isSelected ? CampusColors.amber : (isDark ? CampusColors.borderDark : CampusColors.border),
          ),
        ),
        child: Text(
          label,
          style: CampusTextStyles.labelSM(
            color: isSelected ? CampusColors.amber : (isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary),
          ),
        ),
      ),
    );
  }

  Widget _buildRoleFilterChip(String key, String label) {
    final isSelected = _selectedRoleFilter == key;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedRoleFilter = key);
        _applyFilter(page: 0);
      },
      borderRadius: BorderRadius.circular(CampusRadius.full),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? CampusColors.amber
              : (isDark ? CampusColors.surfaceDark : CampusColors.surface),
          borderRadius: BorderRadius.circular(CampusRadius.full),
          border: Border.all(
            color: isSelected ? CampusColors.amber : (isDark ? CampusColors.borderDark : CampusColors.border),
          ),
        ),
        child: Text(
          label,
          style: CampusTextStyles.labelMD(
            color: isSelected ? Colors.white : (isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary),
          ),
        ),
      ),
    );
  }
}

class AdminUserActionSheet extends ConsumerWidget {
  final Map<String, dynamic> user;

  const AdminUserActionSheet({super.key, required this.user});

  static void show(BuildContext context, WidgetRef ref, Map<String, dynamic> user) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => AdminUserActionSheet(user: user),
    );
  }

  void _showAwardDialog(BuildContext context, WidgetRef ref) {
    final userId = user['id'] as String? ?? '';
    final userName = user['full_name'] as String? ?? 'Campus User';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final surface = isDark ? CampusColors.surfaceDark : CampusColors.surface;
        final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
        final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
        final border = isDark ? CampusColors.borderDark : CampusColors.border;

        return Consumer(
          builder: (context, ref, _) {
            final badgesAsync = ref.watch(userAchievementsByIdProvider(userId));
            final unlockedIds = badgesAsync.value ?? [];
            final allBadges = CampusBadge.getBadgesWithUnlockedList(
              unlockedIds,
              isVerified: user['is_verified'] == true || user['verification_status'] == 'verified',
            );

            return Container(
              height: MediaQuery.of(context).size.height * 0.75,
              padding: const EdgeInsets.all(CampusSpacing.lg),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(CampusRadius.xl)),
                border: Border(top: BorderSide(color: border)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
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
                    const SizedBox(height: CampusSpacing.md),
                    Text(
                      'Manage Badges: $userName',
                      style: CampusTextStyles.headingLG(color: textPrimary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tap any badge to award or revoke credentials from this student profile.',
                      style: CampusTextStyles.bodySM(color: textSecondary),
                    ),
                    const SizedBox(height: CampusSpacing.md),
                    Expanded(
                      child: ListView.separated(
                        itemCount: allBadges.length,
                        separatorBuilder: (_, index) => const SizedBox(height: CampusSpacing.sm),
                        itemBuilder: (context, index) {
                          final badge = allBadges[index];
                          final isUnlocked = badge.isUnlocked;

                          return CampusCard(
                            padding: const EdgeInsets.all(CampusSpacing.md),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: isUnlocked
                                        ? badge.color.withAlpha(isDark ? 40 : 25)
                                        : (isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(badge.iconData, color: isUnlocked ? badge.color : textSecondary, size: 22),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            badge.title,
                                            style: CampusTextStyles.headingSM(
                                              color: isUnlocked ? badge.color : textPrimary,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          if (isUnlocked)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: CampusColors.success.withAlpha(25),
                                                borderRadius: BorderRadius.circular(CampusRadius.xs),
                                              ),
                                              child: Text(
                                                'ACTIVE',
                                                style: CampusTextStyles.labelSM(color: CampusColors.success),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        badge.description,
                                        style: CampusTextStyles.bodySM(color: textSecondary),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: isUnlocked ? CampusColors.error : CampusColors.amber,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.sm)),
                                    elevation: 0,
                                  ),
                                  onPressed: () async {
                                    HapticFeedback.lightImpact();
                                    final controller = ref.read(achievementControllerProvider.notifier);
                                    final auditNotifier = ref.read(adminAuditLogProvider.notifier);

                                    if (isUnlocked) {
                                      final success = await controller.revokeBadge(badge.id, targetUserId: userId);
                                      if (success) {
                                        auditNotifier.recordAction(
                                          adminName: 'Admin',
                                          action: 'Revoked Badge: ${badge.title}',
                                          target: '$userName ($userId)',
                                          category: 'Verification',
                                        );
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text('Revoked ${badge.title} from $userName'),
                                              backgroundColor: CampusColors.amber,
                                            ),
                                          );
                                        }
                                      }
                                    } else {
                                      final success = await controller.awardBadge(badge.id, targetUserId: userId);
                                      if (success) {
                                        auditNotifier.recordAction(
                                          adminName: 'Admin',
                                          action: 'Awarded Badge: ${badge.title}',
                                          target: '$userName ($userId)',
                                          category: 'Verification',
                                        );
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text('🎉 Awarded ${badge.title} to $userName!'),
                                              backgroundColor: CampusColors.success,
                                            ),
                                          );
                                        }
                                      }
                                    }
                                  },
                                  child: Text(
                                    isUnlocked ? 'Revoke' : 'Award',
                                    style: CampusTextStyles.buttonMD(color: Colors.white),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _changeRole(BuildContext context, WidgetRef ref, String newRole) async {
    final supabase = Supabase.instance.client;
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    try {
      final isAdmin = newRole == 'admin';
      final updateData = <String, dynamic>{
        'role': newRole,
        'is_admin': isAdmin,
      };

      await supabase.from('profiles').update(updateData).eq('id', user['id']);

      if (context.mounted) {
        ref.invalidate(adminUsersListProvider);
        navigator.pop();
        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: Text('🎉 Role updated to ${newRole.toUpperCase()}!'),
            backgroundColor: CampusColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        scaffoldMessenger.showSnackBar(
          SnackBar(content: Text('Failed to update role: $e'), backgroundColor: CampusColors.error),
        );
      }
    }
  }

  void _showRoleDialog(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? CampusColors.surfaceDark : CampusColors.surface,
        title: Text('Change User Role', style: CampusTextStyles.headingMD(color: textPrimary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text('Student', style: CampusTextStyles.bodyMD(color: textPrimary)),
              onTap: () {
                Navigator.pop(ctx);
                _changeRole(context, ref, 'student');
              },
            ),
            ListTile(
              title: Text('Landlord / Agent', style: CampusTextStyles.bodyMD(color: textPrimary)),
              onTap: () {
                Navigator.pop(ctx);
                _changeRole(context, ref, 'landlord');
              },
            ),
            ListTile(
              title: Text('Admin', style: CampusTextStyles.bodyMD(color: textPrimary)),
              subtitle: Text('Grants full Admin Command Center access', style: CampusTextStyles.meta(color: textSecondary)),
              onTap: () {
                Navigator.pop(ctx);
                _changeRole(context, ref, 'admin');
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _suspendUser(BuildContext context, WidgetRef ref) async {
    final isCurrentlySuspended = user['is_suspended'] == true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isCurrentlySuspended ? 'Reactivate Account?' : 'Suspend User Account?'),
        content: Text(isCurrentlySuspended
            ? 'Are you sure you want to lift the suspension for ${user['full_name'] ?? 'this user'}?'
            : 'Are you sure you want to suspend ${user['full_name'] ?? 'this user'}? They will immediately lose access to their account.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isCurrentlySuspended ? CampusColors.success : CampusColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isCurrentlySuspended ? 'Reactivate' : 'Suspend Account'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final supabase = Supabase.instance.client;
    try {
      await supabase.from('profiles').update({'is_suspended': !isCurrentlySuspended}).eq('id', user['id']);
      if (context.mounted) {
        ref.invalidate(adminUsersListProvider);
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isCurrentlySuspended ? 'User reactivated!' : 'User account suspended!'),
            backgroundColor: isCurrentlySuspended ? CampusColors.success : CampusColors.error,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isSuspended = user['is_suspended'] == true;
    final surface = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    return Container(
      padding: const EdgeInsets.all(CampusSpacing.lg),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(CampusRadius.xl)),
        border: Border(top: BorderSide(color: border)),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: CampusSpacing.lg),
            Text(
              user['full_name'] ?? 'User Actions',
              style: CampusTextStyles.headingMD(color: textPrimary),
            ),
            const SizedBox(height: CampusSpacing.lg),

            ListTile(
              leading: const Icon(Icons.stars_rounded, color: CampusColors.amber),
              title: Text('Award Achievement Badge', style: CampusTextStyles.bodyMD(color: textPrimary)),
              onTap: () => _showAwardDialog(context, ref),
            ),
            ListTile(
              leading: const Icon(Icons.manage_accounts_rounded, color: CampusColors.info),
              title: Text('Change User Role', style: CampusTextStyles.bodyMD(color: textPrimary)),
              onTap: () => _showRoleDialog(context, ref),
            ),
            ListTile(
              leading: Icon(
                isSuspended ? Icons.check_circle_rounded : Icons.block_rounded,
                color: isSuspended ? CampusColors.success : CampusColors.error,
              ),
              title: Text(
                isSuspended ? 'Reactivate User Account' : 'Suspend User Account',
                style: CampusTextStyles.bodyMD(
                  color: isSuspended ? CampusColors.success : CampusColors.error,
                ),
              ),
              onTap: () => _suspendUser(context, ref),
            ),
          ],
        ),
      ),
    );
  }
}
