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
///
/// Dual-Mode Authentication:
/// 1. Password Sign-In: Direct, instantaneous staff credentials.
/// 2. 6-Digit Direct OTP: In-place verification code dispatched via Resend REST API.
///    Zero external redirect links, zero URL redirect traps.
class AdminLoginScreen extends ConsumerStatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  ConsumerState<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends ConsumerState<AdminLoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _otpController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _otpFocusNode = FocusNode();

  bool _isPasswordMode = true;
  bool _isLoading = false;
  bool _isVerifyingOtp = false;
  bool _obscurePassword = true;
  bool _otpDispatched = false;
  int _cooldownSeconds = 0;
  Timer? _cooldownTimer;
  String? _errorMessage;
  String? _successMessage;

  @override
  void initState() {
    super.initState();
    _otpController.addListener(_onOtpChanged);
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _otpController.removeListener(_onOtpChanged);
    _emailController.dispose();
    _passwordController.dispose();
    _otpController.dispose();
    _otpFocusNode.dispose();
    super.dispose();
  }

  void _onOtpChanged() {
    if (mounted) {
      setState(() {});
      // Auto-trigger verification once all 6 digits are typed
      if (_otpController.text.length == 6 && !_isVerifyingOtp) {
        _verifyOtp();
      }
    }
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
      _successMessage = null;
    });

    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text;

    try {
      final response = await Supabase.instance.client.auth.signInWithPassword(
        email: email,
        password: password,
      );

      if (response.user != null) {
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

  Future<void> _requestOtpCode() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    HapticFeedback.lightImpact();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    final email = _emailController.text.trim().toLowerCase();

    try {
      final response = await Supabase.instance.client.functions.invoke(
        'admin-auth-otp',
        body: {'email': email},
      );

      if (response.status == 200) {
        final data = response.data;
        if (data is Map && data['success'] == true) {
          if (mounted) {
            setState(() {
              _otpDispatched = true;
              _otpController.clear();
              _cooldownSeconds = 60;
              _successMessage = data['message']?.toString() ??
                  'A 6-digit access code has been dispatched to your email.';
            });
            _startCooldownTimer();
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _otpFocusNode.requestFocus();
            });
          }
        } else {
          final err = data is Map ? data['error'] : 'Failed to generate access code.';
          if (mounted) setState(() => _errorMessage = err?.toString());
        }
      } else {
        final err = response.data is Map ? response.data['error'] : 'Failed to send code.';
        if (mounted) {
          setState(() {
            _errorMessage = err?.toString() ?? 'Unable to send code. Please try password sign-in.';
          });
        }
      }
    } on FunctionException catch (e) {
      if (mounted) {
        final details = e.details;
        final msg = details is Map ? (details['error'] ?? details['message']) : details?.toString();
        setState(() {
          _errorMessage = msg?.toString() ?? 'Could not dispatch access code. Please use password sign-in.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Could not dispatch access code. Please use password sign-in.';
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

  Future<void> _verifyOtp() async {
    final code = _otpController.text.trim();
    if (code.length != 6) {
      setState(() {
        _errorMessage = 'Please enter all 6 digits of your access code.';
      });
      return;
    }

    FocusScope.of(context).unfocus();
    HapticFeedback.lightImpact();

    setState(() {
      _isVerifyingOtp = true;
      _errorMessage = null;
    });

    final email = _emailController.text.trim().toLowerCase();

    try {
      final response = await Supabase.instance.client.auth.verifyOTP(
        email: email,
        token: code,
        type: OtpType.email,
      );

      if (response.user != null) {
        ref.invalidate(authUserProvider);
        ref.invalidate(userProfileProvider);
      } else {
        if (mounted) {
          setState(() {
            _errorMessage = 'Verification failed. Please check the code and try again.';
          });
        }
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
          _errorMessage = 'Invalid or expired code. Please request a new one.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isVerifyingOtp = false;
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
            constraints: const BoxConstraints(maxWidth: 460),
            child: CampusCard(
              padding: const EdgeInsets.all(32),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: child,
                ),
                child: _otpDispatched
                    ? _buildOtpVerificationView(isDark)
                    : _buildInitialLoginForm(isDark),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInitialLoginForm(bool isDark) {
    return Form(
      key: _formKey,
      child: Column(
        key: const ValueKey('initial_form'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Column(
              children: [
                // Branded Emblem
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
                      _successMessage = null;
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
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 15,
                          color: _isPasswordMode
                              ? CampusColors.amber
                              : (isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Password',
                          style: CampusTextStyles.labelMD(
                            color: _isPasswordMode
                                ? CampusColors.amber
                                : (isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary),
                          ),
                        ),
                      ],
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
                      _successMessage = null;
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
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.pin_outlined,
                          size: 15,
                          color: !_isPasswordMode
                              ? CampusColors.amber
                              : (isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '6-Digit Code',
                          style: CampusTextStyles.labelMD(
                            color: !_isPasswordMode
                                ? CampusColors.amber
                                : (isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Error Message Banner
          if (_errorMessage != null) ...[
            _buildErrorBanner(_errorMessage!),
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
            // 6-Digit Direct Code Information Callout
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: CampusColors.amber.withAlpha(isDark ? 20 : 15),
                borderRadius: BorderRadius.circular(CampusRadius.sm),
                border: Border.all(color: CampusColors.amber.withAlpha(60)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.shield_outlined, color: CampusColors.amber, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'A direct 6-digit access code will be dispatched to your email via Resend. No external links to click — you verify right here.',
                      style: CampusTextStyles.bodySM(
                        color: isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            CampusButton(
              label: 'Dispatch 6-Digit Access Code',
              isLoading: _isLoading,
              onTap: _isLoading ? () {} : _requestOtpCode,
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

  Widget _buildOtpVerificationView(bool isDark) {
    final currentLength = _otpController.text.length;

    return Column(
      key: const ValueKey('otp_view'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Security Emblem
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: CampusColors.amber.withAlpha(isDark ? 40 : 25),
            shape: BoxShape.circle,
            border: Border.all(color: CampusColors.amber.withAlpha(120), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: CampusColors.amber.withAlpha(60),
                blurRadius: 16,
                spreadRadius: 1,
              ),
            ],
          ),
          child: const Icon(
            Icons.pin_outlined,
            color: CampusColors.amber,
            size: 28,
          ),
        ),
        const SizedBox(height: 16),

        Text(
          'Enter Access Code',
          style: GoogleFonts.instrumentSerif(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),

        Text(
          'Enter the 6-digit verification code sent to:',
          textAlign: TextAlign.center,
          style: CampusTextStyles.bodySM(
            color: isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),

        // Recipient Email Pill + Change button
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: isDark ? CampusColors.surfaceDark : CampusColors.surfaceVariant,
            borderRadius: BorderRadius.circular(CampusRadius.full),
            border: Border.all(color: isDark ? CampusColors.borderDark : CampusColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _emailController.text.trim().toLowerCase(),
                style: CampusTextStyles.labelMD(color: CampusColors.amber),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () {
                  _cooldownTimer?.cancel();
                  setState(() {
                    _otpDispatched = false;
                    _errorMessage = null;
                    _successMessage = null;
                  });
                },
                child: Text(
                  'Change',
                  style: CampusTextStyles.labelSM(
                    color: isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary,
                  ).copyWith(decoration: TextDecoration.underline),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Success message banner
        if (_successMessage != null && _errorMessage == null) ...[
          _buildSuccessBanner(_successMessage!),
          const SizedBox(height: 16),
        ],

        // Error message banner
        if (_errorMessage != null) ...[
          _buildErrorBanner(_errorMessage!),
          const SizedBox(height: 16),
        ],

        // 6-Digit PIN Boxes Layout
        GestureDetector(
          onTap: () => _otpFocusNode.requestFocus(),
          behavior: HitTestBehavior.opaque,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Hidden TextField handling actual keyboard input and paste
              Opacity(
                opacity: 0.0,
                child: SizedBox(
                  width: 300,
                  height: 56,
                  child: TextField(
                    controller: _otpController,
                    focusNode: _otpFocusNode,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                  ),
                ),
              ),

              // Visual 6-Digit Box Representation
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(6, (index) {
                  final hasDigit = index < currentLength;
                  final isCurrentActive = index == currentLength && _otpFocusNode.hasFocus;
                  final digit = hasDigit ? _otpController.text[index] : '';

                  return Container(
                    width: 44,
                    height: 54,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: isDark ? CampusColors.surfaceDark : CampusColors.surface,
                      borderRadius: BorderRadius.circular(CampusRadius.md),
                      border: Border.all(
                        color: isCurrentActive
                            ? CampusColors.amber
                            : (hasDigit
                                ? CampusColors.amber.withAlpha(140)
                                : (isDark ? CampusColors.borderDark : CampusColors.border)),
                        width: isCurrentActive ? 2 : 1.2,
                      ),
                      boxShadow: isCurrentActive
                          ? [
                              BoxShadow(
                                color: CampusColors.amber.withAlpha(70),
                                blurRadius: 10,
                                spreadRadius: 1,
                              ),
                            ]
                          : null,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      digit,
                      style: GoogleFonts.jetBrainsMono(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Verification Submit Button
        CampusButton(
          label: 'Verify & Enter Command Center',
          isLoading: _isVerifyingOtp,
          isDisabled: currentLength != 6,
          onTap: _isVerifyingOtp ? () {} : _verifyOtp,
        ),
        const SizedBox(height: 16),

        // Resend Timer / Action
        if (_cooldownSeconds > 0)
          Text(
            'Resend access code in ${_cooldownSeconds}s',
            style: CampusTextStyles.bodySM(
              color: isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary,
            ),
          )
        else
          TextButton.icon(
            onPressed: _isLoading ? null : _requestOtpCode,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Resend Access Code'),
            style: TextButton.styleFrom(
              foregroundColor: CampusColors.amber,
            ),
          ),
        const SizedBox(height: 8),

        // Switch to password
        TextButton(
          onPressed: () {
            _cooldownTimer?.cancel();
            setState(() {
              _otpDispatched = false;
              _isPasswordMode = true;
              _errorMessage = null;
              _successMessage = null;
            });
          },
          child: Text(
            'Sign in with password instead',
            style: CampusTextStyles.labelSM(
              color: isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSuccessBanner(String message) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CampusColors.success.withAlpha(25),
        borderRadius: BorderRadius.circular(CampusRadius.sm),
        border: Border.all(color: CampusColors.success.withAlpha(80)),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle_outline_rounded, color: CampusColors.success, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: CampusTextStyles.bodySM(color: CampusColors.success),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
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
              message,
              style: CampusTextStyles.bodySM(color: CampusColors.error),
            ),
          ),
        ],
      ),
    );
  }
}
