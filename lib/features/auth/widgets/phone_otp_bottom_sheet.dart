import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:plaza/core/services/termii_service.dart';
import 'package:plaza/core/theme/app_theme.dart';
import '../providers/auth_provider.dart';

class PhoneOtpBottomSheet extends ConsumerStatefulWidget {
  final bool isLinkingOnly; // True if logged-in user is linking their phone for alerts/badge
  const PhoneOtpBottomSheet({super.key, this.isLinkingOnly = false});

  static Future<bool?> show(BuildContext context, {bool isLinkingOnly = false}) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => PhoneOtpBottomSheet(isLinkingOnly: isLinkingOnly),
    );
  }

  @override
  ConsumerState<PhoneOtpBottomSheet> createState() => _PhoneOtpBottomSheetState();
}

class _PhoneOtpBottomSheetState extends ConsumerState<PhoneOtpBottomSheet> {
  final _phoneController = TextEditingController();
  final _pinController = TextEditingController();

  int _step = 1; // 1: Enter Phone, 2: Enter OTP
  bool _isLoading = false;
  bool _sendViaWhatsApp = false;
  String? _pinId;
  String? _formattedPhone;
  String? _errorMessage;

  // Countdown timer for resend
  int _countdown = 60;
  Timer? _timer;

  @override
  void dispose() {
    _phoneController.dispose();
    _pinController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _startCountdown() {
    _countdown = 60;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_countdown > 0) {
        if (mounted) setState(() => _countdown--);
      } else {
        timer.cancel();
      }
    });
  }

  Future<void> _sendOtp({bool viaWhatsApp = false}) async {
    final rawPhone = _phoneController.text.trim();
    if (rawPhone.length < 10) {
      setState(() => _errorMessage = 'Please enter a valid Nigerian phone number');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _sendViaWhatsApp = viaWhatsApp;
    });

    final result = await TermiiService.sendOtp(rawPhone, viaWhatsApp: viaWhatsApp);

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result.isSuccess && result.pinId != null) {
      HapticFeedback.lightImpact();
      setState(() {
        _pinId = result.pinId;
        _formattedPhone = TermiiService.formatNigerianPhoneNumber(rawPhone);
        _step = 2;
      });
      _startCountdown();
    } else {
      setState(() => _errorMessage = result.message ?? 'Failed to send OTP code');
    }
  }

  Future<void> _verifyOtp() async {
    final pin = _pinController.text.trim();
    if (pin.length < 6) {
      setState(() => _errorMessage = 'Please enter the full 6-digit code');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final result = await TermiiService.verifyOtp(pinId: _pinId!, pin: pin);

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result.isVerified) {
      HapticFeedback.mediumImpact();
      final supabase = Supabase.instance.client;
      final currentUserId = supabase.auth.currentUser?.id;

      if (currentUserId != null) {
        // Logged-in user linking their verified phone
        await supabase.from('profiles').update({
          'phone_number': _formattedPhone,
          'phone_verified': true,
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('id', currentUserId);

        ref.invalidate(userProfileProvider);
      } else {
        // Standalone phone login: sign in or sign up via email alias or anonymous session
        final phoneEmail = 'phone_$_formattedPhone@plaza.internal';
        final phonePass = 'Plaza#Secure_${_formattedPhone?.substring(0, 7)}';

        try {
          // Attempt sign in
          await supabase.auth.signInWithPassword(email: phoneEmail, password: phonePass);
        } catch (_) {
          // If account does not exist, create it
          await supabase.auth.signUp(
            email: phoneEmail,
            password: phonePass,
            data: {
              'full_name': 'Student ($_formattedPhone)',
              'phone_number': _formattedPhone,
              'role': 'student',
            },
          );
        }
      }

      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Phone verified: $_formattedPhone'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } else {
      setState(() => _errorMessage = result.message ?? 'Invalid verification code');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Drag handle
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
            const SizedBox(height: 18),

            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.phone_iphone_rounded, color: Colors.green, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _step == 1 ? 'Phone Verification (Termii)' : 'Enter 6-Digit Code',
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
                      ),
                      Text(
                        _step == 1
                            ? 'Instant SMS & WhatsApp OTP for FULAFIA campus'
                            : 'Sent via ${_sendViaWhatsApp ? "WhatsApp" : "SMS"} to +$_formattedPhone',
                        style: TextStyle(color: plaza.textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Error banner if any
            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded, color: Colors.red, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Step 1: Enter Phone Number
            if (_step == 1) ...[
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                autofocus: true,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: 'Nigerian Phone Number',
                  hintText: '0812 345 6789',
                  prefixIcon: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    child: Text('🇳🇬 +234', style: TextStyle(fontWeight: FontWeight.bold, color: plaza.accent, fontSize: 15)),
                  ),
                  prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                  filled: true,
                  fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 18),

              // Action Buttons: Send via SMS / Send via WhatsApp
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _isLoading ? null : () => _sendOtp(viaWhatsApp: false),
                      icon: _isLoading && !_sendViaWhatsApp
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.sms_rounded, size: 18),
                      label: const Text('Send SMS OTP', style: TextStyle(fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: plaza.accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isLoading ? null : () => _sendOtp(viaWhatsApp: true),
                      icon: _isLoading && _sendViaWhatsApp
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.chat_bubble_rounded, color: Colors.green, size: 18),
                      label: const Text('WhatsApp OTP', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: Colors.green),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ],
              ),
            ] else ...[
              // Step 2: Enter 6-Digit PIN
              TextField(
                controller: _pinController,
                keyboardType: TextInputType.number,
                autofocus: true,
                maxLength: 6,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 8),
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  hintText: '••••••',
                  counterText: '',
                  filled: true,
                  fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
                onChanged: (val) {
                  if (val.length == 6) _verifyOtp();
                },
              ),
              const SizedBox(height: 18),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _verifyOtp,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: _isLoading
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                      : const Text('Verify & Continue', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                ),
              ),
              const SizedBox(height: 14),

              // Resend & Switch to WhatsApp
              Center(
                child: _countdown > 0
                    ? Text('Resend code in ${_countdown}s', style: TextStyle(color: plaza.textSecondary, fontSize: 12))
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          TextButton(
                            onPressed: () => _sendOtp(viaWhatsApp: false),
                            child: const Text('Resend SMS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                          ),
                          const Text('•', style: TextStyle(color: Colors.grey)),
                          TextButton(
                            onPressed: () => _sendOtp(viaWhatsApp: true),
                            child: const Text('Send on WhatsApp', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.green)),
                          ),
                        ],
                      ),
              ),
            ],
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
