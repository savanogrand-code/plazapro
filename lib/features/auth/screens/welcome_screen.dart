import 'dart:async';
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

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  int _activeFeatureIndex = 0;
  late final PageController _pageController;
  Timer? _autoPlayTimer;

  final List<Map<String, dynamic>> _features = [
    {
      'icon': Icons.apartment_rounded,
      'title': 'Verified Lodges',
      'highlight': 'Zero-Scam Housing',
      'desc':
          'Explore inspected student lodges, watch virtual video walkthroughs, and chat directly with verified caretakers.',
      'color': const Color(0xFF2563EB),
      'tag': '4K Video Tours',
    },
    {
      'icon': Icons.storefront_rounded,
      'title': 'Student Market',
      'highlight': '0% Commission',
      'desc':
          'Buy & sell phones, laptops, study desks, and dorm essentials with verified students at safe campus spots.',
      'color': const Color(0xFFD97706),
      'tag': 'Instant Receipts',
    },
    {
      'icon': Icons.restaurant_rounded,
      'title': 'Campus Kitchens',
      'highlight': 'Late-Night Food',
      'desc':
          'Order hot jollof, grills, and shawarma from student chefs delivered straight to your hostel gate.',
      'color': const Color(0xFFDC2626),
      'tag': 'Gate Delivery',
    },
    {
      'icon': Icons.menu_book_rounded,
      'title': 'Study Vault',
      'highlight': '100L - 500L Past Qs',
      'desc':
          'Instant access to clean departmental past exam questions, lecture handouts, and curated exam notes.',
      'color': const Color(0xFF059669),
      'tag': 'Free PDF Reader',
    },
    {
      'icon': Icons.confirmation_number_rounded,
      'title': 'Events & Passes',
      'highlight': 'Instant QR Entry',
      'desc':
          'Book tickets to faculty dinners, concerts, and tech summits. Receive scannable QR passes in your inbox.',
      'color': const Color(0xFF7C3AED),
      'tag': 'Email Tickets',
    },
    {
      'icon': Icons.group_rounded,
      'title': 'Roommates',
      'highlight': 'Smart Matching',
      'desc':
          'Find compatible hostel roommates filtered by budget, faculty, sleep habits, and lifestyle preferences.',
      'color': const Color(0xFF0D9488),
      'tag': 'Lifestyle Match',
    },
    {
      'icon': Icons.handyman_rounded,
      'title': 'Campus Services',
      'highlight': 'Student Pros',
      'desc':
          'Hire vetted student barbers, hair stylists, gadget repair technicians, and academic tutors right on campus.',
      'color': const Color(0xFF0284C7),
      'tag': 'Verified Pros',
    },
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _startAutoPlay();
  }

  void _startAutoPlay() {
    _autoPlayTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted) return;
      final next = (_activeFeatureIndex + 1) % _features.length;
      _pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _autoPlayTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeCampus = ref.watch(activeCampusProvider);

    return Scaffold(
      backgroundColor: plaza.bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 6),

              // ── 1. Top Brand Lockup & Campus Switcher ──
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              const Color(0xFF1C1917),
                              isDark ? const Color(0xFF2A241E) : const Color(0xFF332D27),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: plaza.accent.withValues(alpha: 0.35),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: plaza.accent.withValues(alpha: 0.2),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            'P',
                            style: GoogleFonts.instrumentSerif(
                              color: plaza.accent,
                              fontSize: 24,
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
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              height: 1.0,
                              color: isDark ? Colors.white : const Color(0xFF1C1917),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'CAMPUS SUPER-APP',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.4,
                              color: plaza.accent,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  // Campus selector pill
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        CampusSwitcherSheet.show(context);
                      },
                      borderRadius: BorderRadius.circular(22),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: plaza.surfaceColor,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: plaza.accent.withValues(alpha: 0.3),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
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
                            const SizedBox(width: 6),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 120),
                              child: Text(
                                activeCampus.shortName,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: isDark ? Colors.white : const Color(0xFF1C1917),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 3),
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 16,
                              color: plaza.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // ── 2. Editorial Headlines with Rich Pill ──
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: plaza.accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: plaza.accent.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.verified_rounded, size: 14, color: plaza.accent),
                    const SizedBox(width: 6),
                    Text(
                      'Verified ${activeCampus.shortName} Community',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: plaza.accent,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              Text(
                'Everything around\nyour campus in one place.',
                textAlign: TextAlign.center,
                style: GoogleFonts.instrumentSerif(
                  fontSize: 35,
                  height: 1.12,
                  fontWeight: FontWeight.w400,
                  letterSpacing: -0.5,
                  color: isDark ? Colors.white : const Color(0xFF1C1917),
                ),
              ),

              const SizedBox(height: 10),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text(
                  'Verified housing, student marketplace, campus dining, study vaults, and event passes — 100% scam-free.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: plaza.textSecondary,
                    fontSize: 13.5,
                    height: 1.45,
                  ),
                ),
              ),

              const SizedBox(height: 22),

              // ── 3. Interactive Feature Carousel ──
              SizedBox(
                height: 165,
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _features.length,
                  onPageChanged: (index) {
                    setState(() => _activeFeatureIndex = index);
                  },
                  itemBuilder: (context, index) {
                    final item = _features[index];
                    final color = item['color'] as Color;

                    return Container(
                      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: plaza.surfaceColor,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: color.withValues(alpha: 0.25),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: color.withValues(alpha: isDark ? 0.18 : 0.08),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: color.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Icon(
                              item['icon'] as IconData,
                              color: color,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item['title'] as String,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15.5,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: color.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        item['tag'] as String,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color: color,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  item['desc'] as String,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    height: 1.38,
                                    color: plaza.textSecondary,
                                  ),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 10),

              // Carousel Dots Indicator
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_features.length, (index) {
                  final isSelected = _activeFeatureIndex == index;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: isSelected ? 22 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(3),
                      color: isSelected
                          ? plaza.accent
                          : plaza.borderColor.withValues(alpha: 0.7),
                    ),
                  );
                }),
              ),

              const SizedBox(height: 22),

              // ── 4. Genuine Campus Trust Pillars ──
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: plaza.surfaceColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: plaza.borderColor),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildTrustStat(
                      title: 'Verified',
                      label: 'Student Community',
                      icon: Icons.verified_user_outlined,
                      color: const Color(0xFF2563EB),
                    ),
                    Container(
                      width: 1,
                      height: 32,
                      color: plaza.borderColor,
                    ),
                    _buildTrustStat(
                      title: 'Daylight',
                      label: 'Campus Landmarks',
                      icon: Icons.location_on_outlined,
                      color: const Color(0xFFD97706),
                    ),
                    Container(
                      width: 1,
                      height: 32,
                      color: plaza.borderColor,
                    ),
                    _buildTrustStat(
                      title: '0% Fee',
                      label: 'Peer-to-Peer Trades',
                      icon: Icons.savings_outlined,
                      color: const Color(0xFF16A34A),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 26),

              // ── 5. Primary & Secondary CTA Block ──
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
                    padding: const EdgeInsets.symmetric(vertical: 17),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    shadowColor: plaza.accent.withValues(alpha: 0.4),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'Create an Account',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.arrow_forward_rounded, size: 18),
                    ],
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
                      width: 1.2,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    'Sign In to Your Account',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: isDark ? Colors.white : const Color(0xFF1C1917),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 10),

              // Public Guest Exploration Link
              TextButton.icon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  context.push('/explore');
                },
                icon: Icon(
                  Icons.explore_outlined,
                  size: 17,
                  color: plaza.accent,
                ),
                label: Text(
                  'Explore Campus as Guest',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: plaza.accent,
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // ── 6. Legal & Corporate Registration Footer ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'By continuing, you accept our ',
                      style: TextStyle(
                        color: plaza.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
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
                    Text(
                      ' and ',
                      style: TextStyle(
                        color: plaza.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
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
                    Text(
                      '.',
                      style: TextStyle(
                        color: plaza.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),

              GestureDetector(
                onTap: () => LegalTermsSheet.show(context, initialTab: 2),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    ),
  ),
);
}

  Widget _buildTrustStat({
    required String title,
    required String label,
    required IconData icon,
    required Color color,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
            Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.2,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.white60
                : AppColors.lightTextSecondary,
          ),
        ),
      ],
    );
  }
}
