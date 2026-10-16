import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:plaza/core/theme/app_theme.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: plaza.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 8),

              // ── 1. Top Brand Lockup (Verdant Spec) ──
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: plaza.accent, width: 1.5),
                    ),
                    child: Center(
                      child: Text(
                        'P',
                        style: TextStyle(
                          color: plaza.accent,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          fontFamily: GoogleFonts.instrumentSerif().fontFamily,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Plaza',
                    style: GoogleFonts.instrumentSerif(
                      fontSize: 26,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : const Color(0xFF1C1917),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // ── 2. Hero Image Banner ──
              Expanded(
                flex: 5,
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
                        blurRadius: 20,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        'assets/images/1.jpg',
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          color: plaza.accent.withValues(alpha: 0.12),
                          child: Icon(
                            Icons.school_rounded,
                            size: 80,
                            color: plaza.accent,
                          ),
                        ),
                      ),
                      // Subtle gradient overlay for contrast
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.25),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // ── 3. Editorial Headlines ──
              Text(
                'Everything around your campus',
                textAlign: TextAlign.center,
                style: GoogleFonts.instrumentSerif(
                  fontSize: 34,
                  height: 1.15,
                  fontWeight: FontWeight.w400,
                  color: isDark ? Colors.white : const Color(0xFF1C1917),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Find a home, buy and sell, discover events and more.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: plaza.textSecondary,
                  fontSize: 14.5,
                  height: 1.45,
                ),
              ),

              const Spacer(flex: 1),

              // ── 4. Action Buttons ──
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    context.push('/signup');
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
                  child: const Text(
                    'Create an account',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    context.push('/signin');
                  },
                  style: OutlinedButton.styleFrom(
                    backgroundColor: plaza.surfaceColor,
                    foregroundColor: isDark ? Colors.white : const Color(0xFF1C1917),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    side: BorderSide(
                      color: plaza.borderColor,
                      width: 1,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    'Sign in',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15.5,
                      color: isDark ? Colors.white : const Color(0xFF1C1917),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 18),

              // ── 5. Legal Terms Footer ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text.rich(
                  TextSpan(
                    text: 'By continuing, you agree to our ',
                    style: TextStyle(
                      color: plaza.textSecondary,
                      fontSize: 11.5,
                    ),
                    children: [
                      TextSpan(
                        text: 'Privacy Policy',
                        style: TextStyle(
                          color: plaza.accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const TextSpan(text: ' and '),
                      TextSpan(
                        text: 'Terms of Service',
                        style: TextStyle(
                          color: plaza.accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const TextSpan(text: '.'),
                    ],
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }
}

