import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/core/theme/app_colors.dart';
import 'package:plaza/core/theme/app_theme.dart';
import '../../../core/theme/campus_colors.dart';
import 'package:plaza/shared/widgets/campus_switcher_sheet.dart';
import 'package:plaza/shared/widgets/legal_terms_sheet.dart';

// ═══════════════════════════════════════════════════════════════════════════════
// WelcomeScreen — Post-Launch Landing Page (Live since Nov 9, 2026)
// ═══════════════════════════════════════════════════════════════════════════════

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen>
    with TickerProviderStateMixin {
  late final PageController _pageController;
  late final AnimationController _heroController;
  late final AnimationController _pulseController;
  late final AnimationController _shimmerController;
  late final Animation<double> _heroFade;
  late final Animation<Offset> _heroSlide;
  late final Animation<double> _cardStagger;
  Timer? _autoPlayTimer;
  int _activeFeatureIndex = 0;

  final List<_FeatureCard> _features = [
    _FeatureCard(
      icon: Icons.apartment_rounded,
      title: 'Verified Lodges',
      highlight: 'Zero-Scam Housing',
      desc:
          'Inspected student lodges with video tours. Chat directly with verified caretakers. No agents, no stress.',
      color: const Color(0xFF2563EB),
      tag: '4K Video Tours',
      emoji: '🏠',
    ),
    _FeatureCard(
      icon: Icons.storefront_rounded,
      title: 'Student Market',
      highlight: '0% Commission',
      desc:
          'Buy & sell phones, laptops, textbooks with verified students at safe campus meetup spots.',
      color: const Color(0xFFD97706),
      tag: 'Instant Receipt',
      emoji: '🛍️',
    ),
    _FeatureCard(
      icon: Icons.restaurant_rounded,
      title: 'Campus Kitchens',
      highlight: 'Gate Delivery',
      desc:
          'Order jollof, suya, shawarma from verified student chefs. Delivered to your hostel gate.',
      color: const Color(0xFFDC2626),
      tag: 'Live Tracking',
      emoji: '🍲',
    ),
    _FeatureCard(
      icon: Icons.menu_book_rounded,
      title: 'Study Vault',
      highlight: '100L–500L Past Qs',
      desc:
          'Clean departmental past questions, lecture handouts, and curated exam notes. All free.',
      color: const Color(0xFF059669),
      tag: 'Free PDF',
      emoji: '📚',
    ),
    _FeatureCard(
      icon: Icons.confirmation_number_rounded,
      title: 'Events & Passes',
      highlight: 'Instant QR Entry',
      desc:
          'Book tickets to faculty dinners, concerts & tech summits. Scannable QR passes sent instantly.',
      color: const Color(0xFF7C3AED),
      tag: 'Scannable QR',
      emoji: '🎟️',
    ),
    _FeatureCard(
      icon: Icons.group_rounded,
      title: 'Smart Roommates',
      highlight: 'AI Compatibility',
      desc:
          'Find hostel roommates matched by budget, faculty, habits & lifestyle preferences.',
      color: const Color(0xFF0D9488),
      tag: 'Lifestyle Match',
      emoji: '🤝',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController(viewportFraction: 0.88);

    _heroController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();

    _heroFade = CurvedAnimation(
      parent: _heroController,
      curve: const Interval(0.0, 0.7, curve: Curves.easeOut),
    );
    _heroSlide = Tween<Offset>(
      begin: const Offset(0, 0.07),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _heroController,
      curve: const Interval(0.0, 0.7, curve: Curves.easeOutCubic),
    ));
    _cardStagger = CurvedAnimation(
      parent: _heroController,
      curve: const Interval(0.3, 1.0, curve: Curves.easeOut),
    );

    _heroController.forward();
    _startAutoPlay();
  }

  void _startAutoPlay() {
    _autoPlayTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      final next = (_activeFeatureIndex + 1) % _features.length;
      _pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 480),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _autoPlayTimer?.cancel();
    _pageController.dispose();
    _heroController.dispose();
    _pulseController.dispose();
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeCampus = ref.watch(activeCampusProvider);
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0A0A0A) : const Color(0xFFFAF9F7),
      body: Stack(
        children: [
          // ── Ambient background blobs ──────────────────────────────
          _AmbientBlob(isDark: isDark, size: size),

          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // ── 1. TOP NAV ─────────────────────────────────
                      _TopNavRow(
                        isDark: isDark,
                        activeCampusName: activeCampus.shortName,
                        plaza: plaza,
                        onCampusTap: () {
                          HapticFeedback.lightImpact();
                          CampusSwitcherSheet.show(context);
                        },
                      ),

                      const SizedBox(height: 20),

                      // ── 2. LIVE LAUNCH BADGE ──────────────────────
                      FadeTransition(
                        opacity: _heroFade,
                        child: SlideTransition(
                          position: _heroSlide,
                          child: _LiveBadge(
                            isDark: isDark,
                            shimmerController: _shimmerController,
                          ),
                        ),
                      ),

                      const SizedBox(height: 18),

                      // ── 3. HERO HEADLINE ──────────────────────────
                      FadeTransition(
                        opacity: _heroFade,
                        child: SlideTransition(
                          position: _heroSlide,
                          child: _HeroHeadline(isDark: isDark, plaza: plaza),
                        ),
                      ),

                      const SizedBox(height: 20),

                      // ── 4. TRUST STATS ────────────────────────────
                      FadeTransition(
                        opacity: _cardStagger,
                        child: _TrustStatsRow(isDark: isDark, plaza: plaza),
                      ),

                      const SizedBox(height: 24),

                      // ── 5. FEATURE CAROUSEL ───────────────────────
                      FadeTransition(
                        opacity: _cardStagger,
                        child: Column(
                          children: [
                            SizedBox(
                              height: 170,
                              child: PageView.builder(
                                controller: _pageController,
                                itemCount: _features.length,
                                onPageChanged: (i) =>
                                    setState(() => _activeFeatureIndex = i),
                                itemBuilder: (context, index) {
                                  return _FeatureCarouselCard(
                                    feature: _features[index],
                                    isDark: isDark,
                                    plaza: plaza,
                                    isActive: index == _activeFeatureIndex,
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 10),
                            // Dot indicators
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children:
                                  List.generate(_features.length, (i) {
                                final sel = _activeFeatureIndex == i;
                                return AnimatedContainer(
                                  duration: const Duration(milliseconds: 280),
                                  margin:
                                      const EdgeInsets.symmetric(horizontal: 3),
                                  width: sel ? 24 : 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(3),
                                    color: sel
                                        ? plaza.accent
                                        : plaza.borderColor
                                            .withValues(alpha: 0.6),
                                  ),
                                );
                              }),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 22),

                      // ── 6. FEATURE ICON STRIP ─────────────────────
                      FadeTransition(
                        opacity: _cardStagger,
                        child: _FeatureIconStrip(isDark: isDark, plaza: plaza),
                      ),

                      const SizedBox(height: 28),

                      // ── 7. CTA BLOCK ──────────────────────────────
                      FadeTransition(
                        opacity: _cardStagger,
                        child: _CTABlock(
                          isDark: isDark,
                          plaza: plaza,
                          pulseController: _pulseController,
                          onSignUp: () {
                            HapticFeedback.lightImpact();
                            context.push('/signup');
                          },
                          onSignIn: () {
                            HapticFeedback.lightImpact();
                            context.push('/signin');
                          },
                          onGuest: () {
                            HapticFeedback.lightImpact();
                            context.push('/explore');
                          },
                        ),
                      ),

                      const SizedBox(height: 20),

                      // ── 8. LEGAL FOOTER ───────────────────────────
                      FadeTransition(
                        opacity: _cardStagger,
                        child: _LegalFooter(plaza: plaza),
                      ),

                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// DATA MODEL
// ═══════════════════════════════════════════════════════════════════════════════

class _FeatureCard {
  final IconData icon;
  final String title;
  final String highlight;
  final String desc;
  final Color color;
  final String tag;
  final String emoji;

  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.highlight,
    required this.desc,
    required this.color,
    required this.tag,
    required this.emoji,
  });
}

// ═══════════════════════════════════════════════════════════════════════════════
// AMBIENT BACKGROUND BLOBS
// ═══════════════════════════════════════════════════════════════════════════════

class _AmbientBlob extends StatelessWidget {
  final bool isDark;
  final Size size;
  const _AmbientBlob({required this.isDark, required this.size});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          top: -50,
          right: -40,
          child: _Blob(
            diameter: 230,
            color: CampusColors.amber
                .withValues(alpha: isDark ? 0.08 : 0.055),
          ),
        ),
        Positioned(
          bottom: size.height * 0.35,
          left: -50,
          child: _Blob(
            diameter: 190,
            color: const Color(0xFF2563EB)
                .withValues(alpha: isDark ? 0.07 : 0.04),
          ),
        ),
        Positioned(
          bottom: 0,
          right: size.width * 0.1,
          child: _Blob(
            diameter: 150,
            color: const Color(0xFF059669)
                .withValues(alpha: isDark ? 0.06 : 0.035),
          ),
        ),
      ],
    );
  }
}

class _Blob extends StatelessWidget {
  final double diameter;
  final Color color;
  const _Blob({required this.diameter, required this.color});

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

// ═══════════════════════════════════════════════════════════════════════════════
// TOP NAV ROW
// ═══════════════════════════════════════════════════════════════════════════════

class _TopNavRow extends StatelessWidget {
  final bool isDark;
  final String activeCampusName;
  final PlazaThemeExtension plaza;
  final VoidCallback onCampusTap;

  const _TopNavRow({
    required this.isDark,
    required this.activeCampusName,
    required this.plaza,
    required this.onCampusTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Brand Lockup
        Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1C1917), Color(0xFF292524)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: plaza.accent.withValues(alpha: 0.4),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: plaza.accent.withValues(alpha: 0.22),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Center(
                child: Text(
                  'P',
                  style: GoogleFonts.instrumentSerif(
                    color: plaza.accent,
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Plaza',
                  style: GoogleFonts.instrumentSerif(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    height: 1.0,
                    color: isDark ? Colors.white : const Color(0xFF1C1917),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'CAMPUS SUPER-APP',
                  style: TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.6,
                    color: plaza.accent,
                  ),
                ),
              ],
            ),
          ],
        ),

        const Spacer(),

        // Campus Switcher Pill
        GestureDetector(
          onTap: onCampusTap,
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: plaza.accent.withValues(alpha: 0.28),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black
                      .withValues(alpha: isDark ? 0.2 : 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _PulseDot(),
                const SizedBox(width: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 110),
                  child: Text(
                    activeCampusName,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color:
                          isDark ? Colors.white : const Color(0xFF1C1917),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 3),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 15,
                  color: plaza.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// PULSE DOT
// ═══════════════════════════════════════════════════════════════════════════════

class _PulseDot extends StatefulWidget {
  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.4, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) => Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.success.withValues(alpha: _anim.value),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// LIVE LAUNCH BADGE
// ═══════════════════════════════════════════════════════════════════════════════

class _LiveBadge extends StatelessWidget {
  final bool isDark;
  final AnimationController shimmerController;
  const _LiveBadge({required this.isDark, required this.shimmerController});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: shimmerController,
      builder: (_, __) {
        final p = shimmerController.value * 2 - 0.4;
        return Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                CampusColors.amber.withValues(alpha: 0.1),
                CampusColors.amber.withValues(alpha: 0.22),
                CampusColors.amber.withValues(alpha: 0.1),
              ],
              stops: [
                (p - 0.3).clamp(0.0, 1.0),
                p.clamp(0.0, 1.0),
                (p + 0.3).clamp(0.0, 1.0),
              ],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: CampusColors.amber.withValues(alpha: 0.35),
              width: 1.2,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '🎉  NOW LIVE · Launched Nov 9th',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                  color: isDark
                      ? CampusColors.amberLight
                      : CampusColors.amber,
                  letterSpacing: 0.3,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: CampusColors.amber,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'NEW',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// HERO HEADLINE
// ═══════════════════════════════════════════════════════════════════════════════

class _HeroHeadline extends StatelessWidget {
  final bool isDark;
  final PlazaThemeExtension plaza;
  const _HeroHeadline({required this.isDark, required this.plaza});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          'Campus life,\nfinally sorted.',
          textAlign: TextAlign.center,
          style: GoogleFonts.instrumentSerif(
            fontSize: 42,
            height: 1.1,
            fontWeight: FontWeight.w400,
            letterSpacing: -0.8,
            color: isDark ? Colors.white : const Color(0xFF1C1917),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: TextStyle(
                color: plaza.textSecondary,
                fontSize: 14,
                height: 1.5,
              ),
              children: [
                const TextSpan(
                    text: 'Housing, food, books, jobs & events — all '),
                TextSpan(
                  text: 'verified, scam-free',
                  style: TextStyle(
                    color: isDark
                        ? CampusColors.amberLight
                        : CampusColors.amber,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const TextSpan(
                    text: ', built for FULAFIA students.'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// TRUST STATS ROW
// ═══════════════════════════════════════════════════════════════════════════════

class _TrustStatsRow extends StatelessWidget {
  final bool isDark;
  final PlazaThemeExtension plaza;
  const _TrustStatsRow({required this.isDark, required this.plaza});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: plaza.borderColor),
        boxShadow: isDark
            ? []
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _StatItem(
            value: '100%',
            label: 'Scam-Free',
            icon: Icons.shield_rounded,
            color: const Color(0xFF059669),
            isDark: isDark,
          ),
          _VDivider(isDark: isDark),
          _StatItem(
            value: '0%',
            label: 'Commission',
            icon: Icons.savings_rounded,
            color: const Color(0xFFD97706),
            isDark: isDark,
          ),
          _VDivider(isDark: isDark),
          _StatItem(
            value: '8+',
            label: 'Features',
            icon: Icons.apps_rounded,
            color: const Color(0xFF2563EB),
            isDark: isDark,
          ),
          _VDivider(isDark: isDark),
          _StatItem(
            value: 'Live',
            label: 'Right Now',
            icon: Icons.bolt_rounded,
            color: AppColors.success,
            isDark: isDark,
          ),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;
  final Color color;
  final bool isDark;
  const _StatItem({
    required this.value,
    required this.label,
    required this.icon,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: isDark ? Colors.white : const Color(0xFF1C1917),
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w600,
            color: isDark ? Colors.white54 : Colors.black45,
          ),
        ),
      ],
    );
  }
}

class _VDivider extends StatelessWidget {
  final bool isDark;
  const _VDivider({required this.isDark});

  @override
  Widget build(BuildContext context) => Container(
        width: 1,
        height: 36,
        color: isDark ? Colors.white12 : Colors.black12,
      );
}

// ═══════════════════════════════════════════════════════════════════════════════
// FEATURE CAROUSEL CARD
// ═══════════════════════════════════════════════════════════════════════════════

class _FeatureCarouselCard extends StatelessWidget {
  final _FeatureCard feature;
  final bool isDark;
  final PlazaThemeExtension plaza;
  final bool isActive;

  const _FeatureCarouselCard({
    required this.feature,
    required this.isDark,
    required this.plaza,
    required this.isActive,
  });

  @override
  Widget build(BuildContext context) {
    final c = feature.color;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
      margin:
          EdgeInsets.symmetric(horizontal: 6, vertical: isActive ? 0 : 8),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? c.withValues(alpha: 0.07) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isActive
              ? c.withValues(alpha: 0.4)
              : c.withValues(alpha: 0.14),
          width: isActive ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: c.withValues(
                alpha: isActive
                    ? (isDark ? 0.2 : 0.1)
                    : (isDark ? 0.06 : 0.04)),
            blurRadius: isActive ? 24 : 10,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          // Icon Container
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: c.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.withValues(alpha: 0.25)),
            ),
            child: Stack(
              children: [
                Center(child: Icon(feature.icon, color: c, size: 28)),
                Positioned(
                  top: 2,
                  right: 2,
                  child: Text(feature.emoji,
                      style: const TextStyle(fontSize: 14)),
                ),
              ],
            ),
          ),

          const SizedBox(width: 16),

          // Text
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        feature.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15.5,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF1C1917),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: c.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        feature.tag,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          color: c,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                // Highlight pill
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: c.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    feature.highlight,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: c,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  feature.desc,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: plaza.textSecondary,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// FEATURE ICON STRIP
// ═══════════════════════════════════════════════════════════════════════════════

class _FeatureIconStrip extends StatelessWidget {
  final bool isDark;
  final PlazaThemeExtension plaza;
  const _FeatureIconStrip({required this.isDark, required this.plaza});

  static const _items = [
    _IconDef(emoji: '🏠', label: 'Housing', color: Color(0xFF2563EB)),
    _IconDef(emoji: '🛍️', label: 'Market', color: Color(0xFFD97706)),
    _IconDef(emoji: '🍲', label: 'Food', color: Color(0xFFDC2626)),
    _IconDef(emoji: '📚', label: 'Study', color: Color(0xFF059669)),
    _IconDef(emoji: '🎟️', label: 'Events', color: Color(0xFF7C3AED)),
    _IconDef(emoji: '🤝', label: 'Roomies', color: Color(0xFF0D9488)),
    _IconDef(emoji: '🔧', label: 'Services', color: Color(0xFF0284C7)),
    _IconDef(emoji: '💬', label: 'Chat', color: Color(0xFFDB2777)),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Everything in one app',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white60 : Colors.black54,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                '8 features',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  color: AppColors.success,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 72,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final item = _items[i];
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: isDark
                          ? item.color.withValues(alpha: 0.1)
                          : item.color.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: item.color.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Center(
                      child: Text(item.emoji,
                          style: const TextStyle(fontSize: 22)),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.label,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: plaza.textSecondary,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _IconDef {
  final String emoji;
  final String label;
  final Color color;
  const _IconDef(
      {required this.emoji, required this.label, required this.color});
}

// ═══════════════════════════════════════════════════════════════════════════════
// CTA BLOCK
// ═══════════════════════════════════════════════════════════════════════════════

class _CTABlock extends StatelessWidget {
  final bool isDark;
  final PlazaThemeExtension plaza;
  final AnimationController pulseController;
  final VoidCallback onSignUp;
  final VoidCallback onSignIn;
  final VoidCallback onGuest;

  const _CTABlock({
    required this.isDark,
    required this.plaza,
    required this.pulseController,
    required this.onSignUp,
    required this.onSignIn,
    required this.onGuest,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Primary: Join Plaza ──
        AnimatedBuilder(
          animation: pulseController,
          builder: (_, child) {
            final glow = 0.15 + 0.1 * pulseController.value;
            return Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: CampusColors.amber.withValues(alpha: glow),
                    blurRadius: 20 + 8 * pulseController.value,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: child,
            );
          },
          child: GestureDetector(
            onTap: onSignUp,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [CampusColors.amber, Color(0xFFE08C00)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('🚀', style: TextStyle(fontSize: 18)),
                  const SizedBox(width: 10),
                  Text(
                    "Join Plaza — It's Free",
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward_rounded,
                      color: Colors.white, size: 18),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(height: 10),

        // ── Secondary: Sign In ──
        GestureDetector(
          onTap: onSignIn,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark ? Colors.white12 : Colors.black12,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.login_rounded,
                  size: 18,
                  color: isDark ? Colors.white70 : Colors.black54,
                ),
                const SizedBox(width: 8),
                Text(
                  'Sign In to My Account',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color:
                        isDark ? Colors.white : const Color(0xFF1C1917),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 6),

        // ── Ghost: Explore ──
        GestureDetector(
          onTap: onGuest,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.explore_outlined,
                    size: 15, color: plaza.textSecondary),
                const SizedBox(width: 6),
                Text(
                  'Explore Campus as Guest',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: plaza.textSecondary,
                  ),
                ),
                const SizedBox(width: 3),
                Icon(Icons.chevron_right_rounded,
                    size: 14, color: plaza.textSecondary),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// LEGAL FOOTER
// ═══════════════════════════════════════════════════════════════════════════════

class _LegalFooter extends StatelessWidget {
  final PlazaThemeExtension plaza;
  const _LegalFooter({required this.plaza});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('By continuing, you accept our ',
                style: TextStyle(
                    color: plaza.textSecondary, fontSize: 11.5)),
            GestureDetector(
              onTap: () => LegalTermsSheet.show(context, initialTab: 0),
              child: Text(
                'Terms of Service',
                style: TextStyle(
                  color: plaza.accent,
                  fontWeight: FontWeight.w700,
                  fontSize: 11.5,
                ),
              ),
            ),
            Text(' & ',
                style: TextStyle(
                    color: plaza.textSecondary, fontSize: 11.5)),
            GestureDetector(
              onTap: () => LegalTermsSheet.show(context, initialTab: 1),
              child: Text(
                'Privacy Policy',
                style: TextStyle(
                  color: plaza.accent,
                  fontWeight: FontWeight.w700,
                  fontSize: 11.5,
                ),
              ),
            ),
            Text('.',
                style: TextStyle(
                    color: plaza.textSecondary, fontSize: 11.5)),
          ],
        ),

        const SizedBox(height: 10),

        GestureDetector(
          onTap: () => LegalTermsSheet.show(context, initialTab: 2),
          child: Container(
            padding: const EdgeInsets.symmetric(
                horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: plaza.surfaceColor.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: plaza.borderColor.withValues(alpha: 0.5),
              ),
            ),
            child: Text(
              'BT-LINKS CYBER VENTURES • RC/BN: 8626419 • TIN: 33363106-0001',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
                color: plaza.textSecondary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
