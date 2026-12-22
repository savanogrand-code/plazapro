import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/utils/cloudinary_url_helper.dart';
import 'package:plaza/shared/widgets/campus_card.dart';
import 'package:plaza/shared/widgets/campus_empty_state.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import '../providers/admin_audit_provider.dart';

final adminTeamListProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final supabase = Supabase.instance.client;
  final res = await supabase
      .rpc<List<Map<String, dynamic>>>('admin_profiles')
      .or('role.eq.admin,role.eq.super_admin,role.eq.moderator,is_admin.eq.true')
      .order('created_at', ascending: true);
  return List<Map<String, dynamic>>.from(res);
});

class AdminTeamScreen extends ConsumerStatefulWidget {
  const AdminTeamScreen({super.key});

  @override
  ConsumerState<AdminTeamScreen> createState() => _AdminTeamScreenState();
}

class _AdminTeamScreenState extends ConsumerState<AdminTeamScreen> {
  final _emailController = TextEditingController();
  String _selectedRole = 'moderator';

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  void _showAddStaffDialog() {
    _emailController.clear();
    _selectedRole = 'moderator';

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
                    Text('Add Staff Member', style: CampusTextStyles.headingLG(color: textPrimary)),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: textSecondary, size: 22),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Promote an existing student or operator account by email address.',
                  style: CampusTextStyles.bodySM(color: textSecondary),
                ),
                const SizedBox(height: CampusSpacing.lg),

                // Email Input
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  style: CampusTextStyles.bodyMD(color: textPrimary),
                  decoration: InputDecoration(
                    labelText: 'User Email Address',
                    labelStyle: CampusTextStyles.bodySM(color: textSecondary),
                    hintText: 'e.g., moderator@fulafia.edu.ng',
                    hintStyle: CampusTextStyles.bodySM(color: textSecondary),
                    filled: true,
                    fillColor: isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(CampusRadius.md), borderSide: BorderSide(color: border)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(CampusRadius.md), borderSide: BorderSide(color: border)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(CampusRadius.md), borderSide: const BorderSide(color: CampusColors.amber, width: 1.5)),
                  ),
                ),
                const SizedBox(height: CampusSpacing.lg),

                // Role Selector
                Text('ASSIGN OPERATIONAL ROLE', style: CampusTextStyles.labelSM(color: CampusColors.amber)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _buildRoleChoice(
                        role: 'moderator',
                        title: 'Moderator',
                        desc: 'Review verifications, delist items, resolve reports',
                        isSelected: _selectedRole == 'moderator',
                        isDark: isDark,
                        onTap: () => setModalState(() => _selectedRole = 'moderator'),
                      ),
                    ),
                    const SizedBox(width: CampusSpacing.md),
                    Expanded(
                      child: _buildRoleChoice(
                        role: 'admin',
                        title: 'Admin',
                        desc: 'Full moderation, push alerts, broadcasts, analytics',
                        isSelected: _selectedRole == 'admin',
                        isDark: isDark,
                        onTap: () => setModalState(() => _selectedRole = 'admin'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: CampusSpacing.xl),

                // Action Button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => _assignStaffRole(ctx),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: CampusColors.amber,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
                    ),
                    child: Text('Assign Staff Access', style: CampusTextStyles.buttonMD(color: Colors.white)),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildRoleChoice({
    required String role,
    required String title,
    required String desc,
    required bool isSelected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final border = isDark ? CampusColors.borderDark : CampusColors.border;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      borderRadius: BorderRadius.circular(CampusRadius.md),
      child: Container(
        padding: const EdgeInsets.all(CampusSpacing.md),
        decoration: BoxDecoration(
          color: isSelected
              ? CampusColors.amber.withAlpha(isDark ? 40 : 25)
              : (isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant),
          borderRadius: BorderRadius.circular(CampusRadius.md),
          border: Border.all(color: isSelected ? CampusColors.amber : border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  role == 'admin' ? Icons.security_rounded : Icons.gavel_rounded,
                  color: isSelected ? CampusColors.amber : textSecondary,
                  size: 18,
                ),
                const SizedBox(width: 6),
                Text(
                  title,
                  style: CampusTextStyles.headingSM(color: isSelected ? CampusColors.amber : textPrimary),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(desc, style: CampusTextStyles.meta(color: textSecondary)),
          ],
        ),
      ),
    );
  }

  Future<void> _assignStaffRole(BuildContext dialogContext) async {
    final email = _emailController.text.trim();
    if (email.isEmpty) return;

    final supabase = Supabase.instance.client;
    final scaffold = ScaffoldMessenger.of(context);

    try {
      final userRes = await supabase
          .rpc<List<Map<String, dynamic>>>('admin_profiles') // email is private in profiles
          .eq('email', email.toLowerCase())
          .select('id, full_name, role')
          .maybeSingle();

      if (userRes == null) {
        scaffold.showSnackBar(
          const SnackBar(
            content: Text('No registered account found with that email address.'),
            backgroundColor: CampusColors.error,
          ),
        );
        return;
      }

      final userId = userRes['id'];
      final userName = userRes['full_name'] ?? email;

      await supabase.from('profiles').update({
        'role': _selectedRole,
        'is_admin': _selectedRole == 'admin' || _selectedRole == 'super_admin',
      }).eq('id', userId);

      // Log in audit trail
      ref.read(adminAuditLogProvider.notifier).recordAction(
            adminName: 'Super Admin',
            action: 'Promoted to ${_selectedRole.toUpperCase()}',
            target: '$userName ($email)',
            category: 'User',
          );

      ref.invalidate(adminTeamListProvider);
      if (dialogContext.mounted) Navigator.pop(dialogContext);

      scaffold.showSnackBar(
        SnackBar(
          content: Text('🎉 $userName has been granted ${_selectedRole.toUpperCase()} privileges!'),
          backgroundColor: CampusColors.success,
        ),
      );
    } catch (e) {
      scaffold.showSnackBar(
        SnackBar(content: Text('Failed to update role: $e'), backgroundColor: CampusColors.error),
      );
    }
  }

  Future<void> _revokeStaff(Map<String, dynamic> staffMember) async {
    final currentUserId = Supabase.instance.client.auth.currentUser?.id;
    if (staffMember['id'] == currentUserId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You cannot revoke your own admin account.')),
      );
      return;
    }

    if (staffMember['role'] == 'super_admin') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Super Admin privileges cannot be revoked via this tool.')),
      );
      return;
    }

    final supabase = Supabase.instance.client;
    try {
      await supabase.from('profiles').update({
        'role': 'student',
        'is_admin': false,
      }).eq('id', staffMember['id']);

      ref.read(adminAuditLogProvider.notifier).recordAction(
            adminName: 'Super Admin',
            action: 'Revoked Staff Access',
            target: '${staffMember['full_name'] ?? staffMember['email']}',
            category: 'User',
          );

      ref.invalidate(adminTeamListProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Staff privileges revoked from ${staffMember['full_name'] ?? "user"}.'),
            backgroundColor: CampusColors.amber,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Revocation failed: $e'), backgroundColor: CampusColors.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final teamAsync = ref.watch(adminTeamListProvider);
    final profile = ref.watch(userProfileProvider).value;
    final isSuperAdmin = profile?.role == 'super_admin';

    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    if (!isSuperAdmin) {
      return Scaffold(
        backgroundColor: bg,
        appBar: AppBar(backgroundColor: bg, elevation: 0),
        body: Center(
          child: CampusEmptyState(
            icon: Icons.lock_outline_rounded,
            title: 'Super Admin Access Required',
            body: 'Only Super Administrators have permission to manage team accounts.',
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(
          'Admin & Staff Team',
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
            tooltip: 'Refresh Team',
            onPressed: () => ref.invalidate(adminTeamListProvider),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddStaffDialog,
        backgroundColor: CampusColors.amber,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_rounded),
        label: Text('Add Staff', style: CampusTextStyles.buttonMD(color: Colors.white)),
      ),
      body: teamAsync.when(
        data: (staff) {
          if (staff.isEmpty) {
            return Center(
              child: CampusEmptyState(
                icon: Icons.admin_panel_settings_outlined,
                title: 'No Staff Accounts Found',
                body: 'Add team members with moderator or admin privileges.',
                ctaLabel: 'Add Staff Member',
                onCta: _showAddStaffDialog,
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.symmetric(
              horizontal: CampusSpacing.pagePadding,
              vertical: CampusSpacing.lg,
            ),
            itemCount: staff.length,
            separatorBuilder: (_, index) => const SizedBox(height: CampusSpacing.sm),
            itemBuilder: (context, index) {
              final member = staff[index];
              final role = (member['role'] ?? 'admin').toString().toLowerCase();
              final isSuper = role == 'super_admin';
              final isModerator = role == 'moderator';

              final roleColor = isSuper
                  ? const Color(0xFFDC2626)
                  : (isModerator ? const Color(0xFF0D9488) : CampusColors.amber);

              return CampusCard(
                accentTop: isSuper,
                padding: const EdgeInsets.all(CampusSpacing.md),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: roleColor.withAlpha(isDark ? 35 : 20),
                      backgroundImage: member['avatar_url'] != null
                          ? CachedNetworkImageProvider(CloudinaryUrl.avatar(member['avatar_url']))
                          : null,
                      child: member['avatar_url'] == null
                          ? Icon(
                              isSuper
                                  ? Icons.workspace_premium_rounded
                                  : (isModerator ? Icons.gavel_rounded : Icons.admin_panel_settings_rounded),
                              color: roleColor,
                              size: 20,
                            )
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
                                  member['full_name'] ?? 'Staff Operator',
                                  style: CampusTextStyles.headingSM(color: textPrimary),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: roleColor.withAlpha(isDark ? 30 : 18),
                                  borderRadius: BorderRadius.circular(CampusRadius.xs),
                                ),
                                child: Text(
                                  role.replaceAll('_', ' ').toUpperCase(),
                                  style: CampusTextStyles.labelSM(color: roleColor),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            member['email'] ?? 'No email associated',
                            style: CampusTextStyles.bodySM(color: textSecondary),
                          ),
                        ],
                      ),
                    ),
                    if (!isSuper) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline_rounded, color: CampusColors.error, size: 20),
                        tooltip: 'Revoke Access',
                        onPressed: () => _confirmRevocation(context, member),
                      ),
                    ],
                  ],
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator(color: CampusColors.amber)),
        error: (err, _) => Center(
          child: Text('Error loading team: $err', style: CampusTextStyles.bodyMD(color: CampusColors.error)),
        ),
      ),
    );
  }

  void _confirmRevocation(BuildContext context, Map<String, dynamic> member) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? CampusColors.surfaceDark : CampusColors.surface,
        title: Text('Revoke Staff Access?', style: CampusTextStyles.headingMD(color: textPrimary)),
        content: Text(
          'Are you sure you want to revoke staff privileges from ${member['full_name'] ?? "this user"}? They will be demoted to standard student status.',
          style: CampusTextStyles.bodySM(color: textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: CampusTextStyles.buttonMD(color: textSecondary)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _revokeStaff(member);
            },
            style: ElevatedButton.styleFrom(backgroundColor: CampusColors.error),
            child: Text('Revoke Access', style: CampusTextStyles.buttonMD(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
