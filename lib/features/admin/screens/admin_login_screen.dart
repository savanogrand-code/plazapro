import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/campus_colors.dart';
import '../../../core/theme/campus_typography.dart';
import '../../../core/theme/campus_spacing.dart';
import '../../../shared/widgets/campus_button.dart';
import '../../../shared/widgets/campus_card.dart';
import '../../auth/providers/auth_provider.dart';

/// Plaza Admin Portal Sign-In Screen
/// Supports both direct Password authentication and Passwordless Magic Link / OTP.
class AdminLoginScreen extends ConsumerStatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  ConsumerState<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends ConsumerState<AdminLoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = false;
  bool _isPasswordMode = true;
  bool _obscurePassword = true;
  bool _linkDispatched = false;
  int _cooldownSeconds = 0;
  Timer? _cooldownTimer;
  String? _errorMessage;

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _startCooldownTimer() {
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_cooldownSeconds <= 1) {
        timer.cancel();
        if (mounted) setState(() => _cooldownSeconds = 0);
      } else {
        if (mounted) setState(() => _cooldownSeconds--);
      }
    });
  }

  Future<void> _submitPassword() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    HapticFeedback.lightImpact();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text;

    try {
      final response = await Supabase.instance.client.auth.signInWithPassword(
        email: email,
        password: password,
      );

      if (response.user != null) {
        // Refresh Riverpod auth & profile providers so router redirects to dashboard
        ref.invalidate(authUserProvider);
        ref.invalidate(userProfileProvider);
      }
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Authentication error: ${e.toString()}';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _submitMagicLink() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    HapticFeedback.lightImpact();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final email = _emailController.text.trim().toLowerCase();

    try {
      await Supabase.instance.client.auth.signInWithOtp(
        email: email,
        emailRedirectTo: AppConstants.adminPortalUrl,
      );
      if (mounted) {
        setState(() {
          _linkDispatched = true;
          _cooldownSeconds = 60;
        });
        _startCooldownTimer();
      }
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to dispatch magic link. Please use password sign in.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? CampusColors.backgroundDark : CampusColors.background,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: CampusCard(
              padding: const EdgeInsets.all(32),
              child: _linkDispatched ? _buildDispatchedView(isDark) : _buildRequestForm(isDark),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRequestForm(bool isDark) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Column(
              children: [
                // Branded lockup emblem
                Container(
                  width: 64,
                  height: 64,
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
                  padding: const EdgeInsets.all(2),
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF141210),
                      borderRadius: BorderRadius.circular(CampusRadius.md),
                    ),
                    padding: const EdgeInsets.all(10),
                    child: Image.asset(
                      'assets/images/app_icon.png',
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.shield_rounded,
                        color: CampusColors.amber,
                        size: 26,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                Text(
                  'Operations Gateway',
                  style: GoogleFonts.instrumentSerif(
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Plaza Staff & Command Center Access',
                  style: CampusTextStyles.labelMD(
                    color: CampusColors.amber,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Sign in with your authorized administrator credentials.',
                  textAlign: TextAlign.center,
                  style: CampusTextStyles.bodySM(
                    color: isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Authentication Mode Selector
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      _isPasswordMode = true;
                      _errorMessage = null;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: _isPasswordMode
                          ? CampusColors.amber.withAlpha(isDark ? 45 : 30)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(CampusRadius.sm),
                      border: Border.all(
                        color: _isPasswordMode
                            ? CampusColors.amber
                            : (isDark ? CampusColors.borderDark : CampusColors.border),
                      ),
                    ),
                    child: Text(
                      'Password Sign In',
                      textAlign: TextAlign.center,
                      style: CampusTextStyles.labelMD(
                        color: _isPasswordMode
                            ? CampusColors.amber
                            : (isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      _isPasswordMode = false;
                      _errorMessage = null;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: !_isPasswordMode
                          ? CampusColors.amber.withAlpha(isDark ? 45 : 30)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(CampusRadius.sm),
                      border: Border.all(
                        color: !_isPasswordMode
                            ? CampusColors.amber
                            : (isDark ? CampusColors.borderDark : CampusColors.border),
                      ),
                    ),
                    child: Text(
                      'Magic Link / OTP',
                      textAlign: TextAlign.center,
                      style: CampusTextStyles.labelMD(
                        color: !_isPasswordMode
                            ? CampusColors.amber
                            : (isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Error Message Banner
          if (_errorMessage != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: CampusColors.error.withAlpha(25),
                borderRadius: BorderRadius.circular(CampusRadius.sm),
                border: Border.all(color: CampusColors.error.withAlpha(80)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline_rounded, color: CampusColors.error, size: 18),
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

          // Staff Email Field
          Text(
            'Authorized Staff Email',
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
              prefixIcon: const Icon(Icons.mark_email_read_outlined, size: 20),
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
            validator: (val) {
              if (val == null || val.trim().isEmpty) return 'Enter your staff email';
              if (!val.contains('@')) return 'Enter a valid email address';
              return null;
            },
          ),
          const SizedBox(height: 16),

          // Password Field (if in Password mode)
          if (_isPasswordMode) ...[
            Text(
              'Password',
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
                hintText: '••••••••',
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
              validator: (val) {
                if (val == null || val.isEmpty) return 'Enter your password';
                return null;
              },
              onFieldSubmitted: (_) => _submitPassword(),
            ),
            const SizedBox(height: 24),
            CampusButton(
              label: 'Sign In to Command Center',
              isLoading: _isLoading,
              onTap: _isLoading ? () {} : _submitPassword,
            ),
          ] else ...[
            const SizedBox(height: 8),
            CampusButton(
              label: 'Dispatch Secure Access Link',
              isLoading: _isLoading,
              onTap: _isLoading ? () {} : _submitMagicLink,
            ),
          ],
          const SizedBox(height: 16),

          // Return to home / public site
          Center(
            child: TextButton.icon(
              onPressed: () {
                if (kIsWeb) {
                  launchUrl(Uri.parse(AppConstants.landingUrl), webOnlyWindowName: '_self');
                }
              },
              icon: const Icon(Icons.arrow_back_rounded, size: 14),
              label: const Text('Back to Plaza Home'),
              style: TextButton.styleFrom(
                foregroundColor: isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary,
                textStyle: const TextStyle(fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDispatchedView(bool isDark) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: CampusColors.success.withAlpha(isDark ? 45 : 30),
            shape: BoxShape.circle,
            border: Border.all(color: CampusColors.success.withAlpha(80)),
          ),
          child: const Icon(
            Icons.mark_email_read_rounded,
            color: CampusColors.success,
            size: 32,
          ),
        ),
        const SizedBox(height: 20),

        Text(
          'Access Link Dispatched',
          style: GoogleFonts.instrumentSerif(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),

        Text(
          'If this address is registered to an authorized platform administrator, a secure single-use access link has been sent to:',
          textAlign: TextAlign.center,
          style: CampusTextStyles.bodySM(
            color: isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? CampusColors.surfaceDark : CampusColors.surfaceVariant,
            borderRadius: BorderRadius.circular(CampusRadius.sm),
            border: Border.all(color: isDark ? CampusColors.borderDark : CampusColors.border),
          ),
          child: Text(
            _emailController.text.trim().toLowerCase(),
            style: CampusTextStyles.labelMD(color: CampusColors.amber),
          ),
        ),
        const SizedBox(height: 16),

        Text(
          'Open the link in your email on this browser to enter the Admin Command Center.',
          textAlign: TextAlign.center,
          style: CampusTextStyles.bodySM(
            color: isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary,
          ),
        ),
        const SizedBox(height: 28),

        if (_cooldownSeconds > 0)
          Text(
            'Resend link available in ${_cooldownSeconds}s',
            style: CampusTextStyles.labelSM(
              color: isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary,
            ),
          )
        else
          TextButton.icon(
            onPressed: _submitMagicLink,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Resend Access Link'),
            style: TextButton.styleFrom(
              foregroundColor: CampusColors.amber,
            ),
          ),
        const SizedBox(height: 8),

        TextButton(
          onPressed: () {
            _cooldownTimer?.cancel();
            setState(() {
              _linkDispatched = false;
              _cooldownSeconds = 0;
            });
          },
          child: Text(
            'Use password or a different email',
            style: CampusTextStyles.labelSM(
              color: isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
