import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/campus_colors.dart';
import '../../../core/theme/campus_typography.dart';
import '../../../core/theme/campus_spacing.dart';
import '../../../shared/widgets/campus_button.dart';
import '../../../shared/widgets/campus_card.dart';
import '../../auth/providers/auth_provider.dart';

class AdminLoginScreen extends ConsumerStatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  ConsumerState<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends ConsumerState<AdminLoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    HapticFeedback.lightImpact();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authRepo = ref.read(authRepositoryProvider);
      final response = await authRepo.signInWithEmail(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      final user = response.user ?? authRepo.currentUser;
      if (user == null) {
        throw Exception('Sign in failed: No active session returned.');
      }

      // Immediately fetch profile directly from Supabase for instant staff verification
      final profile = await authRepo.getProfile(user.id);
      final role = profile?.role;
      final isStaff = role == 'admin' || role == 'super_admin' || role == 'moderator';

      if (!isStaff) {
        await authRepo.signOut();
        if (mounted) {
          setState(() {
            _isLoading = false;
            _errorMessage =
                'Access denied: This account (${profile?.fullName ?? user.email}) is not granted administrative permissions.';
          });
        }
        return;
      }

      // Refresh Riverpod providers with the verified staff session
      ref.invalidate(userProfileProvider);
      ref.invalidate(authUserProvider);

      if (mounted) {
        context.go('/');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e
              .toString()
              .replaceAll('Exception: ', '')
              .replaceAll('AuthException: ', '');
        });
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? CampusColors.backgroundDark : CampusColors.background,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: CampusCard(
              padding: const EdgeInsets.all(32),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Column(
                        children: [
                          // Logo box: amber gradient ring + dark inner container + full Plaza logo
                          Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(CampusRadius.lg),
                              gradient: const LinearGradient(
                                colors: [Color(0xFFB86B00), Color(0xFFE08600)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: CampusColors.amber.withAlpha(80),
                                  blurRadius: 20,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            padding: const EdgeInsets.all(2.5),
                            child: Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFF1C1917),
                                borderRadius: BorderRadius.circular(CampusRadius.lg - 2),
                              ),
                              clipBehavior: Clip.antiAlias,
                              padding: const EdgeInsets.all(10),
                              child: Image.asset(
                                'assets/images/app_icon.png',
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Plaza Admin Console',
                            style: GoogleFonts.instrumentSerif(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Campus Staff & Moderation Gateway',
                            style: CampusTextStyles.labelMD(color: CampusColors.amber),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),

                    if (_errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: CampusColors.error.withAlpha(25),
                          borderRadius: BorderRadius.circular(CampusRadius.md),
                          border: Border.all(color: CampusColors.error.withAlpha(50)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.error_outline_rounded, size: 18, color: CampusColors.error),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: CampusTextStyles.bodySM(color: CampusColors.error),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    Text(
                      'Admin Email',
                      style: CampusTextStyles.labelMD(
                        color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      style: CampusTextStyles.bodyMD(
                        color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: 'admin@plazapro.shop',
                        prefixIcon: const Icon(Icons.mail_outline_rounded, size: 20),
                        filled: true,
                        fillColor: isDark ? CampusColors.surfaceDark : CampusColors.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(CampusRadius.md),
                          borderSide: BorderSide(
                            color: isDark ? CampusColors.borderDark : CampusColors.border,
                          ),
                        ),
                        contentPadding: const EdgeInsets.all(14),
                      ),
                      validator: (val) => val == null || val.trim().isEmpty ? 'Enter your admin email' : null,
                    ),
                    const SizedBox(height: 16),

                    Text(
                      'Security Password',
                      style: CampusTextStyles.labelMD(
                        color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      style: CampusTextStyles.bodyMD(
                        color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: '••••••••••••',
                        prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            size: 20,
                          ),
                          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                        ),
                        filled: true,
                        fillColor: isDark ? CampusColors.surfaceDark : CampusColors.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(CampusRadius.md),
                          borderSide: BorderSide(
                            color: isDark ? CampusColors.borderDark : CampusColors.border,
                          ),
                        ),
                        contentPadding: const EdgeInsets.all(14),
                      ),
                      validator: (val) => val == null || val.isEmpty ? 'Enter your password' : null,
                    ),
                    const SizedBox(height: 24),

                    CampusButton(
                      label: 'Authorize & Enter Console',
                      isLoading: _isLoading,
                      onTap: _isLoading ? () {} : _submit,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
