import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:plaza/core/theme/app_colors.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/theme/theme_provider.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/shared/widgets/campus_switcher_sheet.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _passwordController = TextEditingController();
  bool _pushNotifications = true;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _updatePassword() async {
    if (_passwordController.text.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password must be at least 6 characters')),
      );
      return;
    }
    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(password: _passwordController.text),
      );
      if (mounted) {
        HapticFeedback.lightImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Password updated successfully!'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        _passwordController.clear();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeCampus = ref.watch(activeCampusProvider);
    final profile = ref.watch(userProfileProvider).value;
    final isVerified = profile?.verificationStatus == 'verified';

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        title: Text(
          'Settings',
          style: GoogleFonts.instrumentSerif(
            fontSize: 30,
            fontWeight: FontWeight.w400,
            color: isDark ? Colors.white : const Color(0xFF1C1917),
          ),
        ),
        backgroundColor: plaza.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
        children: [
          // ── Top User Profile Card ──
          InkWell(
            onTap: () => context.push('/edit-profile'),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: plaza.surfaceColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: plaza.borderColor),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: plaza.accent.withValues(alpha: 0.15),
                    backgroundImage: profile?.avatarUrl != null
                        ? CachedNetworkImageProvider(profile!.avatarUrl!)
                        : null,
                    child: profile?.avatarUrl == null
                        ? Text(
                            (profile?.fullName ?? 'U').isNotEmpty
                                ? (profile?.fullName ?? 'U').substring(0, 1).toUpperCase()
                                : 'U',
                            style: TextStyle(
                              color: plaza.accent,
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile?.fullName ?? 'Plaza Student',
                          style: GoogleFonts.instrumentSerif(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white : const Color(0xFF1C1917),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          profile?.role == 'landlord'
                              ? 'Verified Landlord'
                              : profile?.role == 'guest'
                                  ? 'Campus Guest'
                                  : 'Verified Student',
                          style: TextStyle(
                            fontSize: 12,
                            color: plaza.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: plaza.textSecondary),
                ],
              ),
            ),
          ),

          const SizedBox(height: 22),

          // ── ACCOUNT ──
          _buildSectionHeader('ACCOUNT', plaza),
          _buildSettingsGroup(
            isDark: isDark,
            plaza: plaza,
            children: [
              _buildSettingsTile(
                title: 'Active Campus',
                icon: Icons.school_outlined,
                plaza: plaza,
                trailingText: activeCampus.shortName,
                trailingTextColor: plaza.accent,
                onTap: () => CampusSwitcherSheet.show(context),
              ),
              const Divider(height: 1),
              _buildSettingsTile(
                title: 'Edit profile',
                icon: Icons.person_outline_rounded,
                plaza: plaza,
                onTap: () => context.push('/edit-profile'),
              ),
              const Divider(height: 1),
              _buildSettingsTile(
                title: 'Verification',
                icon: Icons.verified_user_outlined,
                plaza: plaza,
                trailingText: isVerified ? 'Verified' : 'Unverified',
                trailingTextColor: isVerified ? AppColors.success : plaza.accent,
                onTap: () => context.push('/verification'),
              ),
              if (profile != null && profile.isAdmin) ...[
                const Divider(height: 1),
                _buildSettingsTile(
                  title: 'Admin Control Center',
                  icon: Icons.admin_panel_settings_outlined,
                  plaza: plaza,
                  onTap: () => context.push('/admin'),
                ),
              ],
            ],
          ),

          const SizedBox(height: 20),

          // ── PREFERENCES ──
          _buildSectionHeader('PREFERENCES', plaza),
          _buildSettingsGroup(
            isDark: isDark,
            plaza: plaza,
            children: [
              SwitchListTile(
                secondary: Icon(Icons.notifications_none_rounded, color: plaza.textSecondary, size: 22),
                title: const Text('Notifications', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
                value: _pushNotifications,
                activeThumbColor: plaza.accent,
                onChanged: (val) {
                  HapticFeedback.selectionClick();
                  setState(() => _pushNotifications = val);
                },
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: Icon(
                  isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                  color: plaza.textSecondary,
                  size: 22,
                ),
                title: Text(
                  isDark ? 'Dark mode enabled' : 'Dark mode',
                  style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
                ),
                value: isDark,
                activeThumbColor: plaza.accent,
                onChanged: (_) {
                  HapticFeedback.lightImpact();
                  ref.read(themeModeProvider.notifier).toggle();
                },
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ── PRIVACY & SECURITY ──
          _buildSectionHeader('PRIVACY & SECURITY', plaza),
          _buildSettingsGroup(
            isDark: isDark,
            plaza: plaza,
            children: [
              _buildSettingsTile(
                title: 'Privacy controls',
                icon: Icons.lock_outline_rounded,
                plaza: plaza,
                onTap: () => _showSafetyTips(context),
              ),
              const Divider(height: 1),
              _buildSettingsTile(
                title: 'Blocked users',
                icon: Icons.block_flipped,
                plaza: plaza,
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('No blocked users found.')),
                  );
                },
              ),
              const Divider(height: 1),
              _buildSettingsTile(
                title: 'Change Password',
                icon: Icons.key_outlined,
                plaza: plaza,
                onTap: () => _showChangePasswordDialog(context),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ── SUPPORT ──
          _buildSectionHeader('SUPPORT', plaza),
          _buildSettingsGroup(
            isDark: isDark,
            plaza: plaza,
            children: [
              _buildSettingsTile(
                title: 'Help center',
                icon: Icons.help_outline_rounded,
                plaza: plaza,
                onTap: () => _showSafetyTips(context),
              ),
              const Divider(height: 1),
              _buildSettingsTile(
                title: 'Contact Plaza',
                icon: Icons.mail_outline_rounded,
                plaza: plaza,
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Plaza Support: support@plazacampus.ng')),
                  );
                },
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ── ABOUT ──
          _buildSectionHeader('ABOUT', plaza),
          _buildSettingsGroup(
            isDark: isDark,
            plaza: plaza,
            children: [
              _buildSettingsTile(
                title: 'Terms of Service',
                icon: Icons.description_outlined,
                plaza: plaza,
                onTap: () => _showTermsDialog(context),
              ),
              const Divider(height: 1),
              _buildSettingsTile(
                title: 'Privacy Policy',
                icon: Icons.shield_outlined,
                plaza: plaza,
                onTap: () => _showPrivacyDialog(context),
              ),
              const Divider(height: 1),
              _buildSettingsTile(
                title: 'About Plaza',
                icon: Icons.info_outline_rounded,
                plaza: plaza,
                onTap: () => _showAboutDialog(context),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // ── Account Signout & Delete ──
          _buildSettingsGroup(
            isDark: isDark,
            plaza: plaza,
            children: [
              _buildSettingsTile(
                title: 'Sign Out',
                icon: Icons.logout_rounded,
                plaza: plaza,
                iconColor: Colors.redAccent,
                titleColor: Colors.redAccent,
                onTap: () => _showSignOutDialog(context, ref),
              ),
              const Divider(height: 1),
              _buildSettingsTile(
                title: 'Delete Account',
                icon: Icons.delete_outline_rounded,
                plaza: plaza,
                iconColor: Colors.redAccent,
                titleColor: Colors.redAccent,
                onTap: () => _showDeleteAccountDialog(context, ref),
              ),
            ],
          ),

          const SizedBox(height: 32),

          // ── Legal Brand Footer (Blueprint spec) ──
          Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: plaza.accent, width: 1.2),
                    ),
                    child: Center(
                      child: Text(
                        'P',
                        style: TextStyle(
                          color: plaza.accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Plaza is a product of BT-LINKS CYBER VENTURES',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: plaza.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'RC / BN: 8626419  •  TIN: 33363106-0001',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: plaza.textSecondary.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, PlazaThemeExtension plaza) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: plaza.textSecondary,
        ),
      ),
    );
  }

  Widget _buildSettingsGroup({
    required bool isDark,
    required PlazaThemeExtension plaza,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: plaza.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: plaza.borderColor),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildSettingsTile({
    required String title,
    required IconData icon,
    required PlazaThemeExtension plaza,
    required VoidCallback onTap,
    Color? iconColor,
    Color? titleColor,
    String? trailingText,
    Color? trailingTextColor,
  }) {
    return ListTile(
      leading: Icon(icon, color: iconColor ?? plaza.textSecondary, size: 21),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: 14,
          color: titleColor,
        ),
      ),
      trailing: trailingText != null
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  trailingText,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: trailingTextColor ?? plaza.textSecondary,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded, size: 18, color: plaza.textSecondary),
              ],
            )
          : Icon(Icons.chevron_right_rounded, size: 18, color: plaza.textSecondary),
      onTap: onTap,
    );
  }

  void _showChangePasswordDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'New Password',
                hintText: 'Minimum 6 characters',
                prefixIcon: Icon(Icons.lock_outline_rounded),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _updatePassword();
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  void _showAboutDialog(BuildContext context) {
    final activeCampus = ref.read(activeCampusProvider);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('About Plaza'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Plaza — Your campus super-app.',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Plaza is built specifically for ${activeCampus.name} (${activeCampus.shortName}) students, verified hosts, and campus residents.',
            ),
            const SizedBox(height: 12),
            const Text(
              'Operated by BT-LINKS CYBER VENTURES\nRC / BN: 8626419 | TIN: 33363106-0001',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  void _showSignOutDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign Out'),
        content: const Text('Are you sure you want to sign out of Plaza?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              HapticFeedback.mediumImpact();
              await Supabase.instance.client.auth.signOut();
              ref.invalidate(authUserProvider);
              if (context.mounted) {
                context.go('/welcome');
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }

  void _showSafetyTips(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('🛡️ Campus Safety Guidelines',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
            const SizedBox(height: 12),
            const Text('• Always meet in well-lit public campus locations (e.g. Faculty buildings, Student Center).',
                style: TextStyle(fontSize: 14, height: 1.4)),
            const SizedBox(height: 8),
            const Text('• For hostel rentals, physically inspect the room and verify the landlord before making payments.',
                style: TextStyle(fontSize: 14, height: 1.4)),
            const SizedBox(height: 8),
            const Text('• Test all electronic devices and textbooks before confirming receipt.',
                style: TextStyle(fontSize: 14, height: 1.4)),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('I Understand'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showTermsDialog(BuildContext context) {
    final activeCampus = ref.read(activeCampusProvider);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Terms of Service'),
        content: SingleChildScrollView(
          child: Text(
            'Plaza is a product of BT-LINKS CYBER VENTURES (RC / BN: 8626419 | TIN: 33363106-0001), the multi-campus marketplace for ${activeCampus.shortName} and participating university communities.\n\n'
            '1. Users must provide accurate listing information.\n'
            '2. Fraudulent listings, counterfeit items, or illegal substances are strictly prohibited.\n'
            '3. Violations will result in permanent account suspension and reporting to campus authorities.',
            style: const TextStyle(height: 1.4),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  void _showPrivacyDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Privacy Policy'),
        content: const SingleChildScrollView(
          child: Text(
            'Plaza values your privacy. We only collect details necessary to facilitate student trades and verified hostel accommodations.\n\n'
            'Plaza is operated by BT-LINKS CYBER VENTURES (CAC Reg. No. 8626419).\n\n'
            '• Phone numbers and contact info are only shared with your consent.\n'
            '• Student ID cards submitted for verification are securely processed.\n'
            '• We do not sell user data to third parties.',
            style: TextStyle(height: 1.4),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  void _showDeleteAccountDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Account', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text(
          'Are you sure you want to permanently delete your Plaza account? All your active listings, chat history, and saved items will be deleted.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              final userId = Supabase.instance.client.auth.currentUser?.id;
              if (userId != null) {
                await Supabase.instance.client.from('profiles').delete().eq('id', userId);
                await Supabase.instance.client.auth.signOut();
                ref.invalidate(authUserProvider);
                if (context.mounted) {
                  context.go('/welcome');
                }
              }
            },
            child: const Text('Permanently Delete'),
          ),
        ],
      ),
    );
  }
}
