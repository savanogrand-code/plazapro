import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_typography.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _pulseAnimation;
  late final Animation<double> _logoFadeIn;
  late final Animation<double> _logoScale;
  late final Animation<double> _textFadeIn;
  late final Animation<double> _taglineFadeIn;
  late final Animation<double> _loaderFadeIn;
  late final Animation<double> _footerFadeIn;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );

    // Logo fade-in and scale: 0ms → 800ms
    _logoFadeIn = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.33, curve: Curves.easeOut),
      ),
    );
    _logoScale = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.33, curve: Curves.easeOutBack),
      ),
    );

    // "Plaza" text fade-in: 300ms → 900ms
    _textFadeIn = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.125, 0.375, curve: Curves.easeOut),
      ),
    );

    // Tagline fade-in: 500ms → 1100ms
    _taglineFadeIn = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.21, 0.46, curve: Curves.easeOut),
      ),
    );

    // Loader fade-in: 800ms → 1300ms
    _loaderFadeIn = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.33, 0.54, curve: Curves.easeOut),
      ),
    );

    // Footer fade-in: 1200ms → 2000ms
    _footerFadeIn = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.50, 0.83, curve: Curves.easeOut),
      ),
    );

    // Pulsating glow (loops after initial sequence)
    _pulseAnimation = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.33, 1.0, curve: Curves.easeInOut),
      ),
    );

    _controller.forward();
    // After the entrance sequence, loop the pulse
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _controller.repeat(reverse: true);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context, ) {
    final plaza = context.plaza;
    final size = MediaQuery.of(context).size;

    return Scaffold(
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return Stack(
            children: [
              // ── Background gradient ──────────────────────────────
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFF0C0B0A),
                      Color(0xFF1C1917),
                    ],
                  ),
                ),
              ),

              // ── Decorative floating circles ─────────────────────
              Positioned(
                top: size.height * 0.12,
                left: -60,
                child: _GlowCircle(
                  diameter: 220,
                  color: plaza.accent.withValues(alpha: 0.06),
                ),
              ),
              Positioned(
                top: size.height * 0.55,
                right: -80,
                child: _GlowCircle(
                  diameter: 280,
                  color: plaza.accent.withValues(alpha: 0.04),
                ),
              ),
              Positioned(
                bottom: size.height * 0.08,
                left: size.width * 0.3,
                child: _GlowCircle(
                  diameter: 160,
                  color: plaza.accent.withValues(alpha: 0.05),
                ),
              ),

              // ── Subtle radial accent glow (center) ──────────────
              Center(
                child: Container(
                  width: 400,
                  height: 400,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        plaza.accent.withValues(alpha: 0.07),
                        plaza.accent.withValues(alpha: 0.02),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.45, 1.0],
                    ),
                  ),
                ),
              ),

              // ── Grid overlay ────────────────────────────────────
              Positioned.fill(
                child: CustomPaint(
                  painter: _GridPainter(
                    color: Colors.white.withValues(alpha: 0.02),
                  ),
                ),
              ),

              // ── Main content ────────────────────────────────────
              SafeArea(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Spacer(flex: 3),
                      // Logo
                      FadeTransition(
                        opacity: _logoFadeIn,
                        child: ScaleTransition(
                          scale: _logoScale,
                          child: _buildLogo(plaza),
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Brand text — "Plaza" directly below the logo box
                      FadeTransition(
                        opacity: _textFadeIn,
                        child: _buildBrandText(plaza),
                      ),
                      const SizedBox(height: 6),
                      // Tagline directly under "Plaza"
                      FadeTransition(
                        opacity: _taglineFadeIn,
                        child: Text(
                          'Your campus. One super-app.',
                          textAlign: TextAlign.center,
                          style: AppTypography.bodyMedium.copyWith(
                            color: plaza.textSecondary,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 56),
                      // Dot loader
                      FadeTransition(
                        opacity: _loaderFadeIn,
                        child: _PulsingDotLoader(color: plaza.accent),
                      ),
                      const Spacer(flex: 3),
                      // Footer
                      FadeTransition(
                        opacity: _footerFadeIn,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 28),
                          child: Text(
                            'A product of BT-LINKS CYBER VENTURES',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.8,
                              color: plaza.textSecondary.withValues(alpha: 0.5),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildLogo(PlazaThemeExtension plaza) {
    return AnimatedBuilder(
      animation: _pulseAnimation,
      builder: (context, child) {
        final glowScale = _pulseAnimation.value;
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(36),
            boxShadow: [
              BoxShadow(
                color: plaza.accent.withValues(alpha: 0.28 * glowScale),
                blurRadius: 48 * glowScale,
                spreadRadius: 6 * glowScale,
              ),
            ],
          ),
          child: Container(
            width: 160,
            height: 160,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(36),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  plaza.accent,
                  plaza.accent.withValues(alpha: 0.6),
                ],
              ),
            ),
            padding: const EdgeInsets.all(3),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF1C1917),
                borderRadius: BorderRadius.circular(33),
              ),
              clipBehavior: Clip.antiAlias,
              padding: const EdgeInsets.all(14),
              child: Image.asset(
                'assets/images/app_icon.png',
                fit: BoxFit.contain,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBrandText(PlazaThemeExtension plaza) {
    return ShaderMask(
      shaderCallback: (bounds) => LinearGradient(
        colors: [
          Colors.white,
          Colors.white.withValues(alpha: 0.75),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(bounds),
      child: Text(
        'Plaza',
        style: AppTypography.displayMedium.copyWith(
          fontSize: 42,
          color: Colors.white, // gets masked by shader
          fontWeight: FontWeight.w400,
        ),
      ),
    );
  }
}

// ─── Pulsing 3-dot loader ────────────────────────────────────────────────────

class _PulsingDotLoader extends StatefulWidget {
  const _PulsingDotLoader({required this.color});

  final Color color;

  @override
  State<_PulsingDotLoader> createState() => _PulsingDotLoaderState();
}

class _PulsingDotLoaderState extends State<_PulsingDotLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _dotController;

  @override
  void initState() {
    super.initState();
    _dotController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _dotController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _dotController,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (index) {
            // Stagger each dot by 0.2 of the cycle
            final delay = index * 0.2;
            final t = (_dotController.value - delay) % 1.0;
            // Sin curve for smooth pulse: peak at 0.25
            final scale = 0.4 + 0.6 * math.sin(t * math.pi).clamp(0.0, 1.0);
            final opacity =
                0.3 + 0.7 * math.sin(t * math.pi).clamp(0.0, 1.0);

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Transform.scale(
                scale: scale,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color.withValues(alpha: opacity),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

// ─── Blurred glow circle ─────────────────────────────────────────────────────

class _GlowCircle extends StatelessWidget {
  const _GlowCircle({required this.diameter, required this.color});

  final double diameter;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, Colors.transparent],
          stops: const [0.0, 1.0],
        ),
      ),
    );
  }
}

// ─── Subtle grid overlay painter ─────────────────────────────────────────────

class _GridPainter extends CustomPainter {
  _GridPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 0.5;

    const spacing = 48.0;

    // Vertical lines
    for (double x = 0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    // Horizontal lines
    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter oldDelegate) =>
      color != oldDelegate.color;
}
