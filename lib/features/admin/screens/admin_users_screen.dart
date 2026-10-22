import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/cloudinary_url_helper.dart';
import '../../profile/models/campus_badge.dart';
import '../../profile/providers/achievement_provider.dart';
import '../providers/admin_audit_provider.dart';

final adminUsersListProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final supabase = Supabase.instance.client;
  final res = await supabase.from('profiles').select().order('created_at', ascending: false).limit(100);
  return List<Map<String, dynamic>>.from(res);
});

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> {
  String _searchQuery = '';
  String _selectedRoleFilter = 'all'; // 'all', 'student', 'landlord', 'admin', 'suspended'

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final usersState = ref.watch(adminUsersListProvider);

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        title: const Text('Manage Campus Users', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Column(
        children: [
          // Search input
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: Container(
              height: 46,
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(16),
              ),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Search by student name or role...',
                  hintStyle: TextStyle(color: plaza.textSecondary, fontSize: 13),
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                onChanged: (val) => setState(() => _searchQuery = val.toLowerCase()),
              ),
            ),
          ),

          // Role Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                _buildFilterChip('all', 'All Users'),
                const SizedBox(width: 8),
                _buildFilterChip('student', 'Students'),
                const SizedBox(width: 8),
                _buildFilterChip('landlord', 'Landlords'),
                const SizedBox(width: 8),
                _buildFilterChip('admin', 'Admins'),
                const SizedBox(width: 8),
                _buildFilterChip('suspended', 'Suspended'),
              ],
            ),
          ),

          Expanded(
            child: usersState.when(
              data: (users) {
                final filtered = users.where((u) {
                  final name = (u['full_name'] ?? '').toString().toLowerCase();
                  final role = (u['role'] ?? '').toString().toLowerCase();
                  final isAdmin = u['is_admin'] == true;
                  final isSuspended = u['is_suspended'] == true;

                  // Search filter
                  final matchesSearch = name.contains(_searchQuery) || role.contains(_searchQuery);
                  if (!matchesSearch) return false;

                  // Role filter
                  switch (_selectedRoleFilter) {
                    case 'student':
                      return role == 'student';
                    case 'landlord':
                      return role == 'landlord' || role == 'both';
                    case 'admin':
                      return isAdmin || role == 'admin';
                    case 'suspended':
                      return isSuspended;
                    default:
                      return true;
                  }
                }).toList();

                if (filtered.isEmpty) {
                  return const Center(child: Text('No users found matching filters.'));
                }

                return ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final user = filtered[index];
                    final isSuspended = user['is_suspended'] == true;
                    final isVerified = user['is_verified'] == true;
                    final isAdmin = user['is_admin'] == true || user['role'] == 'admin';

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
                        ),
                      ),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        onTap: () {
                          HapticFeedback.lightImpact();
                          AdminUserActionSheet.show(context, ref, user);
                        },
                        leading: Stack(
                          children: [
                            CircleAvatar(
                              radius: 22,
                              backgroundColor: isSuspended
                                  ? Colors.red.withValues(alpha: 0.15)
                                  : (isAdmin ? Colors.purple.withValues(alpha: 0.15) : plaza.accent.withValues(alpha: 0.15)),
                              backgroundImage: user['avatar_url'] != null ? CachedNetworkImageProvider(CloudinaryUrl.avatar(user['avatar_url'])) : null,
                              child: user['avatar_url'] == null
                                  ? Icon(
                                      isSuspended
                                          ? Icons.block
                                          : (isAdmin ? Icons.admin_panel_settings_rounded : Icons.person_rounded),
                                      color: isSuspended
                                          ? Colors.red
                                          : (isAdmin ? Colors.purple : plaza.accent),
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
                                  decoration: const BoxDecoration(color: Colors.blue, shape: BoxShape.circle),
                                  child: const Icon(Icons.check, color: Colors.white, size: 8),
                                ),
                              ),
                          ],
                        ),
                        title: Text(
                          user['full_name'] ?? 'Unknown User',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        subtitle: Text(
                          '${isAdmin ? "ADMIN • " : ""}${user['role']?.toUpperCase() ?? 'STUDENT'} · ${(user['campus_id'] ?? 'fulafia').toString().toUpperCase()} · ${isSuspended ? "SUSPENDED" : "ACTIVE"}',
                          style: TextStyle(
                            color: isSuspended ? Colors.red : (isAdmin ? Colors.purple : plaza.textSecondary),
                            fontSize: 11,
                            fontWeight: (isSuspended || isAdmin) ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                        trailing: const Icon(Icons.more_vert_rounded, color: Colors.grey, size: 20),
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error: $err')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String key, String label) {
    final isSelected = _selectedRoleFilter == key;
    final plaza = context.plaza;

    return FilterChip(
      selected: isSelected,
      label: Text(label),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        color: isSelected ? Colors.white : plaza.textSecondary,
      ),
      selectedColor: plaza.accent,
      checkmarkColor: Colors.white,
      onSelected: (_) {
        HapticFeedback.selectionClick();
        setState(() => _selectedRoleFilter = key);
      },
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
        return Consumer(
          builder: (context, ref, _) {
            final badgesAsync = ref.watch(userAchievementsByIdProvider(userId));
            final unlockedIds = badgesAsync.value ?? [];
            final allBadges = CampusBadge.getBadgesWithUnlockedList(
              unlockedIds,
              isVerified: user['is_verified'] == true || user['verification_status'] == 'verified',
            );

            return Container(
              height: MediaQuery.of(context).size.height * 0.7,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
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
                          color: Colors.grey.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Manage Badges: $userName',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tap any badge to award or revoke from this student.',
                      style: TextStyle(color: isDark ? Colors.white60 : Colors.black54, fontSize: 12),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: ListView.separated(
                        itemCount: allBadges.length,
                        separatorBuilder: (_, index) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final badge = allBadges[index];
                          final isUnlocked = badge.isUnlocked;

                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isUnlocked
                                  ? badge.color.withValues(alpha: isDark ? 0.15 : 0.08)
                                  : (isDark ? Colors.white.withValues(alpha: 0.03) : Colors.black.withValues(alpha: 0.02)),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isUnlocked
                                    ? badge.color.withValues(alpha: 0.4)
                                    : (isDark ? Colors.white10 : Colors.black12),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: isUnlocked ? badge.color.withValues(alpha: 0.2) : Colors.grey.withValues(alpha: 0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(badge.iconData, color: isUnlocked ? badge.color : Colors.grey, size: 22),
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
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 14,
                                              color: isUnlocked ? badge.color : (isDark ? Colors.white70 : Colors.black87),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          if (isUnlocked)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: Colors.green.withValues(alpha: 0.15),
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: const Text(
                                                'ACTIVE',
                                                style: TextStyle(color: Colors.green, fontSize: 9, fontWeight: FontWeight.bold),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        badge.description,
                                        style: TextStyle(color: isDark ? Colors.white54 : Colors.black54, fontSize: 11),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: isUnlocked ? Colors.red.shade900.withValues(alpha: 0.7) : badge.color,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
                                          adminName: 'Chief Admin',
                                          action: 'Revoked Badge: ${badge.title}',
                                          target: '$userName ($userId)',
                                          category: 'Verification',
                                        );
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text('Revoked ${badge.title} from $userName')),
                                          );
                                        }
                                      }
                                    } else {
                                      final success = await controller.awardBadge(badge.id, targetUserId: userId);
                                      if (success) {
                                        auditNotifier.recordAction(
                                          adminName: 'Chief Admin',
                                          action: 'Awarded Badge: ${badge.title}',
                                          target: '$userName ($userId)',
                                          category: 'Verification',
                                        );
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text('🎉 Awarded ${badge.title} to $userName!'),
                                              backgroundColor: Colors.green,
                                            ),
                                          );
                                        }
                                      }
                                    }
                                  },
                                  child: Text(
                                    isUnlocked ? 'Revoke' : 'Award',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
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
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      try {
        final isAdmin = newRole == 'admin';
        await supabase.from('profiles').update({
          'is_admin': isAdmin,
        }).eq('id', user['id']);

        if (context.mounted) {
          ref.invalidate(adminUsersListProvider);
          navigator.pop();
          scaffoldMessenger.showSnackBar(
            SnackBar(
              content: Text('🎉 Admin status set to ${isAdmin ? "ADMIN" : "USER"}!'),
              backgroundColor: Colors.green,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } catch (fallbackError) {
        if (context.mounted) {
          scaffoldMessenger.showSnackBar(
            SnackBar(
              content: Text('Failed to update role: $e'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    }
  }

  void _showRoleDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change User Role', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('Student'),
              onTap: () {
                Navigator.pop(ctx);
                _changeRole(context, ref, 'student');
              },
            ),
            ListTile(
              title: const Text('Landlord / Agent'),
              onTap: () {
                Navigator.pop(ctx);
                _changeRole(context, ref, 'landlord');
              },
            ),
            ListTile(
              title: const Text('Admin'),
              subtitle: const Text('Grants full Admin Command Center access', style: TextStyle(fontSize: 11)),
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
    final supabase = Supabase.instance.client;
    try {
      final isCurrentlySuspended = user['is_suspended'] == true;
      await supabase.from('profiles').update({'is_suspended': !isCurrentlySuspended}).eq('id', user['id']);
      if (context.mounted) {
        ref.invalidate(adminUsersListProvider);
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(isCurrentlySuspended ? 'User reactivated!' : 'User suspended!')));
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

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey.shade900 : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: AppSpacing.lg),
            Text(user['full_name'] ?? 'User Actions', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
            const SizedBox(height: AppSpacing.xl),

            ListTile(
              leading: const Icon(Icons.stars_rounded, color: Colors.amber),
              title: const Text('Award Achievement Badge', style: TextStyle(fontWeight: FontWeight.bold)),
              onTap: () => _showAwardDialog(context, ref),
            ),
            ListTile(
              leading: const Icon(Icons.manage_accounts_rounded, color: Colors.blue),
              title: const Text('Change User Role', style: TextStyle(fontWeight: FontWeight.bold)),
              onTap: () => _showRoleDialog(context, ref),
            ),
            ListTile(
              leading: Icon(isSuspended ? Icons.check_circle_rounded : Icons.block_rounded, color: isSuspended ? Colors.green : Colors.red),
              title: Text(isSuspended ? 'Reactivate User' : 'Suspend User', style: TextStyle(color: isSuspended ? Colors.green : Colors.red, fontWeight: FontWeight.bold)),
              onTap: () => _suspendUser(context, ref),
            ),
          ],
        ),
      ),
    );
  }
}
