import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:plaza/core/services/funnel_tracker.dart';
import 'package:plaza/core/theme/app_colors.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'package:plaza/features/auth/widgets/phone_otp_bottom_sheet.dart';

class GuestPromptSheet extends ConsumerWidget {
  final String actionTitle;
  final String? message;

  const GuestPromptSheet({
    super.key,
    this.actionTitle = 'Sign in required',
    this.message,
  });

  static Future<void> show(
    BuildContext context, {
    String actionTitle = 'Sign in required',
    String? message,
  }) {
    HapticFeedback.lightImpact();
    FunnelTracker.track('auth_prompt_shown', metadata: {'action': actionTitle});
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => GuestPromptSheet(
        actionTitle: actionTitle,
        message: message,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final authLoading = ref.watch(authControllerProvider).isLoading;

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      decoration: BoxDecoration(
        color: plaza.bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.black12,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: plaza.accent.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(
                  color: plaza.accent.withValues(alpha: 0.3),
                  width: 1.5,
                ),
              ),
              child: Center(
                child: Icon(
                  Icons.lock_person_rounded,
                  color: plaza.accent,
                  size: 28,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              actionTitle,
              textAlign: TextAlign.center,
              style: GoogleFonts.instrumentSerif(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white : AppColors.lightTextPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message ??
                  'Create an account or sign in to message verified campus hosts, negotiate prices, book event tickets, and save listings.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: plaza.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
            // 1-tap Google Sign-In
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: authLoading
                    ? null
                    : () {
                        HapticFeedback.lightImpact();
                        FunnelTracker.track('auth_google_tapped', metadata: {'from': 'guest_sheet'});
                        Navigator.pop(context);
                        ref.read(authControllerProvider.notifier).signInWithGoogle();
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: plaza.accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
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
                        fontSize: 17,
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
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            // 1-tap Phone OTP
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: authLoading
                    ? null
                    : () {
                        HapticFeedback.lightImpact();
                        FunnelTracker.track('auth_otp_tapped', metadata: {'from': 'guest_sheet'});
                        Navigator.pop(context);
                        PhoneOtpBottomSheet.show(context);
                      },
                icon: const Icon(Icons.phone_iphone_rounded, size: 18, color: AppColors.success),
                label: Text(
                  'Continue with Phone OTP (SMS)',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    color: isDark ? Colors.white : const Color(0xFF1C1917),
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: plaza.surfaceColor,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: BorderSide(color: plaza.borderColor),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    Navigator.pop(context);
                    context.push('/signup');
                  },
                  child: Text(
                    'Use Email',
                    style: TextStyle(
                      fontSize: 13,
                      color: plaza.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text('•', style: TextStyle(color: plaza.textSecondary)),
                TextButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    Navigator.pop(context);
                    context.push('/signin');
                  },
                  child: Text(
                    'Sign In',
                    style: TextStyle(
                      fontSize: 13,
                      color: plaza.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text('•', style: TextStyle(color: plaza.textSecondary)),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    'Keep Browsing',
                    style: TextStyle(
                      fontSize: 13,
                      color: plaza.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
