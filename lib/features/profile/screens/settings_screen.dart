import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/theme/theme_provider.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'package:plaza/features/auth/widgets/phone_otp_bottom_sheet.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _pushNotifications = true;
  bool _dealAlerts = true;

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
    setState(() => _isLoading = true);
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
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final profile = ref.watch(userProfileProvider).value;
    final isVerified = profile?.verificationStatus == 'verified';

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        title: const Text('Settings & Security',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          // Section 0: General & Verification
          Text('Account & Preferences',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: plaza.accent)),
          const SizedBox(height: AppSpacing.sm),
          Container(
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: isDark
                      ? Colors.white10
                      : Colors.black.withValues(alpha: 0.06)),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    isVerified ? Icons.verified_rounded : Icons.verified_user_outlined,
                    color: isVerified ? Colors.blue : Colors.grey,
                  ),
                  title: const Text('Student ID Verification',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                    isVerified ? 'Verified Student Status' : 'Not verified · Tap to verify',
                    style: TextStyle(
                      color: isVerified ? Colors.blue : Colors.orange,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/verification'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    profile?.phoneNumber != null ? Icons.phone_android_rounded : Icons.phone_outlined,
                    color: profile?.phoneNumber != null ? Colors.green : Colors.grey,
                  ),
                  title: const Text('Phone Verification (SMS)',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                    profile?.phoneNumber != null
                        ? '+${profile!.phoneNumber} · Verified for SMS security alerts'
                        : 'Not linked · Tap to verify Nigerian number',
                    style: TextStyle(
                      color: profile?.phoneNumber != null ? Colors.green : Colors.orange,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    PhoneOtpBottomSheet.show(context, isLinkingOnly: true);
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: Icon(isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, color: Colors.amber),
                  title: Text(isDark ? 'Light Mode' : 'Dark Mode',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(isDark ? 'Switch to light theme' : 'Switch to dark theme'),
                  value: isDark,
                  onChanged: (_) {
                    HapticFeedback.lightImpact();
                    ref.read(themeModeProvider.notifier).toggle();
                  },
                ),
                if (profile != null && profile.isAdmin) ...[
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.admin_panel_settings_rounded, color: Colors.purple),
                    title: const Text('Admin Control Center',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: const Text('Manage campus announcements & reports'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push('/admin'),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.xl),

          // Section 2: Notifications
          Text('Notification Preferences',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: plaza.accent)),
          const SizedBox(height: AppSpacing.sm),
          Container(
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: isDark
                      ? Colors.white10
                      : Colors.black.withValues(alpha: 0.06)),
            ),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Campus Notifications',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Get instant alerts for messages and updates'),
                  value: _pushNotifications,
                  onChanged: (val) {
                    HapticFeedback.selectionClick();
                    setState(() => _pushNotifications = val);
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Deal Alerts',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Notifications when sellers counter or accept'),
                  value: _dealAlerts,
                  onChanged: (val) {
                    HapticFeedback.selectionClick();
                    setState(() => _dealAlerts = val);
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.xl),
          
          // Section 3: Appearance
          Text('Appearance',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: plaza.accent)),
          const SizedBox(height: AppSpacing.sm),
          Container(
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: isDark
                      ? Colors.white10
                      : Colors.black.withValues(alpha: 0.06)),
            ),
            child: ListTile(
              leading: Icon(isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, color: Colors.amber),
              title: Text(isDark ? 'Light Mode' : 'Dark Mode', style: const TextStyle(fontWeight: FontWeight.w700)),
              trailing: Switch(
                value: isDark,
                onChanged: (_) {
                  HapticFeedback.lightImpact();
                  ref.read(themeModeProvider.notifier).toggle();
                },
              ),
            ),
          ),

          const SizedBox(height: AppSpacing.xl),

          // Section 4: Security & Password Update
          Text('Account Security',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: plaza.accent)),
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: isDark
                      ? Colors.white10
                      : Colors.black.withValues(alpha: 0.06)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Change Password',
                    hintText: 'Enter new password (min 6 chars)',
                    prefixIcon: Icon(Icons.lock_outline_rounded),
                  ),
                ),
                const SizedBox(height: 14),
                _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _updatePassword,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: plaza.accent,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text('Security & Password Update'),
                        ),
                      ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.xl),

          // Section 5: Legal & Support
          Text('About & Community',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: plaza.accent)),
          const SizedBox(height: AppSpacing.sm),
          Container(
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: isDark
                      ? Colors.white10
                      : Colors.black.withValues(alpha: 0.06)),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.security_rounded, color: Colors.blue),
                  title: const Text('Campus Safety Tips', style: TextStyle(fontWeight: FontWeight.w700)),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => _showSafetyTips(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.description_outlined, color: Colors.green),
                  title: const Text('Terms of Service', style: TextStyle(fontWeight: FontWeight.w700)),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => _showTermsDialog(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined, color: Colors.purple),
                  title: const Text('Privacy Policy', style: TextStyle(fontWeight: FontWeight.w700)),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => _showPrivacyDialog(context),
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.xl),

          // Section 6: Account Actions (Sign Out / Delete)
          Container(
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.logout_rounded, color: Colors.redAccent),
                  title: const Text('Sign Out',
                      style: TextStyle(
                          color: Colors.redAccent, fontWeight: FontWeight.w900)),
                  onTap: () => _showSignOutDialog(context, ref),
                ),
                const Divider(height: 1, color: Colors.redAccent),
                ListTile(
                  leading: const Icon(Icons.delete_forever_rounded,
                      color: Colors.redAccent),
                  title: const Text('Delete Account',
                      style: TextStyle(
                          color: Colors.redAccent, fontWeight: FontWeight.bold)),
                  subtitle: const Text('Permanently remove your listings and data', style: TextStyle(color: Colors.redAccent)),
                  onTap: () => _showDeleteAccountDialog(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          // About Plaza — Legal Entity Footer
          Column(
            children: [
              Text(
                'Plaza',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: plaza.textSecondary),
              ),
              const SizedBox(height: 2),
              Text(
                'A product of BT-LINKS CYBER VENTURES',
                style: TextStyle(fontSize: 12, color: plaza.textSecondary),
              ),
              const SizedBox(height: 2),
              Text(
                'RC / BN: 8626419  ·  TIN: 33363106-0001',
                style: TextStyle(fontSize: 11, color: plaza.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 40),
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
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Terms of Service'),
        content: const SingleChildScrollView(
          child: Text(
            'Plaza is a product of BT-LINKS CYBER VENTURES (CAC Reg. No. 8626419), the peer-to-peer campus marketplace for FULAFIA students and verified landlords.\n\n'
            '1. Users must provide accurate listing information.\n'
            '2. Fraudulent listings, counterfeit items, or illegal substances are strictly prohibited.\n'
            '3. Violations will result in permanent account suspension and reporting to campus authorities.',
            style: TextStyle(height: 1.4),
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
