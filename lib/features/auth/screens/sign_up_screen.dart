import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/core/theme/app_colors.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/shared/widgets/campus_switcher_sheet.dart';
import 'package:plaza/shared/widgets/legal_terms_sheet.dart';
import 'package:plaza/shared/widgets/plaza_button.dart';
import '../providers/auth_provider.dart';
import '../widgets/phone_otp_bottom_sheet.dart';

class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final _formKey = GlobalKey<FormState>();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _agreedToTerms = false;
  bool _showEmailForm = false;
  String _passwordStrength = 'Too short';
  int _strengthSegment = 0; // 0 to 4
  Color _strengthColor = Colors.grey;

  @override
  void initState() {
    super.initState();
    _passwordController.addListener(_evalPasswordStrength);
    _confirmPasswordController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _evalPasswordStrength() {
    final pwd = _passwordController.text;
    if (pwd.isEmpty) {
      setState(() {
        _passwordStrength = 'Too short';
        _strengthSegment = 0;
        _strengthColor = Colors.grey;
      });
      return;
    }

    int score = 0;
    if (pwd.length >= 6) score++;
    if (pwd.length >= 8) score++;
    if (RegExp(r'[0-9]').hasMatch(pwd)) score++;
    if (RegExp(r'[!@#\$&*~_.,-]').hasMatch(pwd)) score++;

    setState(() {
      if (pwd.length < 6) {
        _passwordStrength = 'Too short (min 6 chars)';
        _strengthSegment = 1;
        _strengthColor = AppColors.error;
      } else if (score <= 2) {
        _passwordStrength = 'Fair';
        _strengthSegment = 2;
        _strengthColor = Colors.orange;
      } else if (score == 3) {
        _passwordStrength = 'Good';
        _strengthSegment = 3;
        _strengthColor = Colors.blue;
      } else {
        _passwordStrength = 'Strong & Secure';
        _strengthSegment = 4;
        _strengthColor = AppColors.success;
      }
    });
  }

  void _submit() {
    if (!_agreedToTerms) {
      HapticFeedback.mediumImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.shield_outlined, color: Colors.white, size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Please accept the Terms of Service to create your account.',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    if (_formKey.currentState!.validate()) {
      FocusScope.of(context).unfocus();
      HapticFeedback.lightImpact();
      final phone = _phoneController.text.trim();
      ref.read(authControllerProvider.notifier).signUp(
            _emailController.text.trim(),
            _passwordController.text,
            _nameController.text.trim(),
            phoneNumber: phone.isNotEmpty ? phone : null,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final authState = ref.watch(authControllerProvider);
    final activeCampus = ref.watch(activeCampusProvider);

    ref.listen<AsyncValue>(authControllerProvider, (_, state) {
      if (!state.isLoading && state.hasError) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error_outline_rounded, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    state.error.toString().replaceAll('Exception: ', ''),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: theme.colorScheme.error,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    });

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: plaza.surfaceColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: plaza.borderColor),
            ),
            child: const Icon(Icons.arrow_back_ios_new_rounded, size: 16),
          ),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/welcome');
            }
          },
        ),
        actions: [
          // Active campus selector
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: InkWell(
              onTap: () {
                HapticFeedback.lightImpact();
                CampusSwitcherSheet.show(context);
              },
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: plaza.surfaceColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: plaza.accent.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.success,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      activeCampus.shortName,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF1C1917),
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: plaza.textSecondary),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 6),

                // Monogram Icon & Editorial Header
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            const Color(0xFF1C1917),
                            isDark ? const Color(0xFF2A241E) : const Color(0xFF332D27),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: plaza.accent.withValues(alpha: 0.4),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: plaza.accent.withValues(alpha: 0.25),
                            blurRadius: 14,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          'P',
                          style: GoogleFonts.instrumentSerif(
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                            color: plaza.accent,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Create Account',
                            style: GoogleFonts.instrumentSerif(
                              fontSize: 34,
                              fontWeight: FontWeight.w600,
                              height: 1.05,
                              color: isDark ? Colors.white : AppColors.lightTextPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Join verified ${activeCampus.shortName} students',
                            style: TextStyle(
                              color: plaza.textSecondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                // ── FASTEST 1-TAP SIGN UP (Google + Phone OTP) ──
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: authState.isLoading
                        ? null
                        : () {
                            HapticFeedback.lightImpact();
                            ref
                                .read(authControllerProvider.notifier)
                                .signInWithGoogle();
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: plaza.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'G',
                          style: TextStyle(
                            fontFamily: 'sans-serif',
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Continue with Google (1-Tap)',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      PhoneOtpBottomSheet.show(context);
                    },
                    icon: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Icon(
                        Icons.phone_iphone_rounded,
                        size: 16,
                        color: AppColors.success,
                      ),
                    ),
                    label: Text(
                      'Sign Up with Phone OTP (Termii SMS)',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: isDark ? Colors.white : const Color(0xFF1C1917),
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: plaza.surfaceColor,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      side: BorderSide(color: plaza.borderColor, width: 1.2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // Expandable Email + Password fallback
                InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _showEmailForm = !_showEmailForm);
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Expanded(child: Divider(color: plaza.borderColor)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'OR USE EMAIL & PASSWORD',
                                style: TextStyle(
                                  color: plaza.textSecondary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.1,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                _showEmailForm
                                    ? Icons.keyboard_arrow_up_rounded
                                    : Icons.keyboard_arrow_down_rounded,
                                size: 18,
                                color: plaza.textSecondary,
                              ),
                            ],
                          ),
                        ),
                        Expanded(child: Divider(color: plaza.borderColor)),
                      ],
                    ),
                  ),
                ),

                if (_showEmailForm) ...[
                  const SizedBox(height: 16),
                  // ── SECTION 1: STUDENT IDENTITY ──
                Row(
                  children: [
                    Text(
                      'STUDENT IDENTITY',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        color: plaza.accent,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Divider(color: plaza.borderColor)),
                  ],
                ),
                const SizedBox(height: 14),

                // 1. Full Name
                Text(
                  'Full Name',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white70 : const Color(0xFF332D27),
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    hintText: 'e.g. Samuel Adebayo',
                    prefixIcon: Icon(
                      Icons.person_outline_rounded,
                      size: 20,
                      color: plaza.accent,
                    ),
                    filled: true,
                    fillColor: plaza.surfaceColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: plaza.borderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: plaza.borderColor),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: plaza.accent, width: 1.8),
                    ),
                    contentPadding: const EdgeInsets.all(16),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Full name is required';
                    }
                    if (value.trim().length < 2) {
                      return 'Please enter your full legal or student name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // 2. Email Address
                Text(
                  'Campus or Personal Email',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white70 : const Color(0xFF332D27),
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _emailController,
                  decoration: InputDecoration(
                    hintText: 'student@${activeCampus.shortName.toLowerCase()}.edu.ng',
                    prefixIcon: Icon(
                      Icons.mail_outline_rounded,
                      size: 20,
                      color: plaza.accent,
                    ),
                    filled: true,
                    fillColor: plaza.surfaceColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: plaza.borderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: plaza.borderColor),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: plaza.accent, width: 1.8),
                    ),
                    contentPadding: const EdgeInsets.all(16),
                  ),
                  keyboardType: TextInputType.emailAddress,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Email is required';
                    }
                    if (!value.contains('@')) {
                      return 'Please enter a valid email address';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // 3. Phone Number
                Text(
                  'Phone Number (Optional)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white70 : const Color(0xFF332D27),
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _phoneController,
                  decoration: InputDecoration(
                    hintText: '0801 234 5678',
                    prefixIcon: Icon(
                      Icons.phone_outlined,
                      size: 20,
                      color: plaza.accent,
                    ),
                    filled: true,
                    fillColor: plaza.surfaceColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: plaza.borderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: plaza.borderColor),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: plaza.accent, width: 1.8),
                    ),
                    contentPadding: const EdgeInsets.all(16),
                  ),
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 24),

                // ── SECTION 2: SECURITY & PASSWORDS ──
                Row(
                  children: [
                    Text(
                      'ACCOUNT SECURITY',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        color: plaza.accent,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Divider(color: plaza.borderColor)),
                  ],
                ),
                const SizedBox(height: 14),

                // 4. Password
                Text(
                  'Password',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white70 : const Color(0xFF332D27),
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _passwordController,
                  decoration: InputDecoration(
                    hintText: 'Min. 6 characters',
                    prefixIcon: Icon(
                      Icons.lock_outline_rounded,
                      size: 20,
                      color: plaza.accent,
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                        size: 20,
                        color: plaza.textSecondary,
                      ),
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                    filled: true,
                    fillColor: plaza.surfaceColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: plaza.borderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: plaza.borderColor),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: plaza.accent, width: 1.8),
                    ),
                    contentPadding: const EdgeInsets.all(16),
                  ),
                  obscureText: _obscurePassword,
                  validator: (value) => value == null || value.length < 6
                      ? 'Password must be at least 6 characters'
                      : null,
                ),

                // 4-Segmented visual password strength meter
                if (_passwordController.text.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (int i = 1; i <= 4; i++)
                        Expanded(
                          child: Container(
                            height: 4,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(2),
                              color: i <= _strengthSegment
                                  ? _strengthColor
                                  : plaza.borderColor,
                            ),
                          ),
                        ),
                      const SizedBox(width: 10),
                      Text(
                        _passwordStrength,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: _strengthColor,
                        ),
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: 16),

                // 5. Confirm Password
                Text(
                  'Confirm Password',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white70 : const Color(0xFF332D27),
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _confirmPasswordController,
                  decoration: InputDecoration(
                    hintText: 'Re-enter your password',
                    prefixIcon: Icon(
                      Icons.lock_reset_rounded,
                      size: 20,
                      color: plaza.accent,
                    ),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_confirmPasswordController.text.isNotEmpty &&
                            _confirmPasswordController.text == _passwordController.text)
                          const Padding(
                            padding: EdgeInsets.only(right: 6),
                            child: Icon(Icons.check_circle_rounded, color: AppColors.success, size: 20),
                          ),
                        IconButton(
                          icon: Icon(
                            _obscureConfirmPassword
                                ? Icons.visibility_off_rounded
                                : Icons.visibility_rounded,
                            size: 20,
                            color: plaza.textSecondary,
                          ),
                          onPressed: () => setState(
                              () => _obscureConfirmPassword = !_obscureConfirmPassword),
                        ),
                      ],
                    ),
                    filled: true,
                    fillColor: plaza.surfaceColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: plaza.borderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: plaza.borderColor),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: plaza.accent, width: 1.8),
                    ),
                    contentPadding: const EdgeInsets.all(16),
                  ),
                  obscureText: _obscureConfirmPassword,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please confirm your password';
                    }
                    if (value != _passwordController.text) {
                      return 'Passwords do not match';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 22),

                // Terms Acceptance Checkbox Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: plaza.surfaceColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _agreedToTerms
                          ? plaza.accent.withValues(alpha: 0.4)
                          : plaza.borderColor,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: Checkbox(
                          value: _agreedToTerms,
                          onChanged: (val) {
                            HapticFeedback.selectionClick();
                            setState(() => _agreedToTerms = val ?? false);
                          },
                          activeColor: plaza.accent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Wrap(
                          children: [
                            Text(
                              'I agree to the ',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: plaza.textSecondary,
                                height: 1.4,
                              ),
                            ),
                            GestureDetector(
                              onTap: () => LegalTermsSheet.show(context, initialTab: 0),
                              child: Text(
                                'Terms of Service',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: plaza.accent,
                                ),
                              ),
                            ),
                            Text(
                              ' and ',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: plaza.textSecondary,
                              ),
                            ),
                            GestureDetector(
                              onTap: () => LegalTermsSheet.show(context, initialTab: 1),
                              child: Text(
                                'Privacy Policy',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: plaza.accent,
                                ),
                              ),
                            ),
                            Text(
                              ' of BT-LINKS CYBER VENTURES (RC: 8626419).',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: plaza.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Submit Button
                SizedBox(
                  width: double.infinity,
                  child: PlazaButton(
                    label: 'Create Your Plaza Account',
                    loading: authState.isLoading,
                    onPressed: authState.isLoading ? null : _submit,
                  ),
                ),
                ], // end if (_showEmailForm)
                const SizedBox(height: 26),

                // Switch to Sign In
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: plaza.surfaceColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: plaza.borderColor),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Already have an account? ',
                        style: TextStyle(
                          color: plaza.textSecondary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          context.pushReplacement('/signin');
                        },
                        child: Text(
                          'Sign In',
                          style: TextStyle(
                            color: plaza.accent,
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
