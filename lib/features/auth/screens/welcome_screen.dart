import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:plaza/core/providers/campus_provider.dart';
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

  final List<Map<String, dynamic>> _features = [
    {
      'icon': Icons.apartment_rounded,
      'title': 'Verified Lodges',
      'highlight': 'Zero-Scam Housing',
      'desc': 'Discover verified student hostels with video walk-throughs and direct host chats.',
      'color': const Color(0xFF2563EB),
    },
    {
      'icon': Icons.storefront_rounded,
      'title': 'Student Market',
      'highlight': 'Peer-to-Peer Trade',
      'desc': 'Buy and sell textbooks, electronics, and dorm appliances at designated safe spots.',
      'color': const Color(0xFFD97706),
    },
    {
      'icon': Icons.confirmation_number_rounded,
      'title': 'Events & Passes',
      'highlight': 'Instant QR Tickets',
      'desc': 'Grab tickets to campus concerts, seminars, and faculty dinners in seconds.',
      'color': const Color(0xFF7C3AED),
    },
    {
      'icon': Icons.group_rounded,
      'title': 'Roommates',
      'highlight': 'Smart Matching',
      'desc': 'Match with compatible peers based on habits, study routines, and rent budget.',
      'color': const Color(0xFF0D9488),
    },
    {
      'icon': Icons.menu_book_rounded,
      'title': 'Study Vault',
      'highlight': 'Academic Hub',
      'desc': 'Access departmental lecture notes, past questions, and research materials.',
      'color': const Color(0xFF059669),
    },
  ];

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeCampus = ref.watch(activeCampusProvider);

    return Scaffold(
      backgroundColor: plaza.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 8),

              // ── 1. Top Brand Lockup & Campus Switcher ──
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1C1917),
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Center(
                          child: Text(
                            'P',
                            style: GoogleFonts.instrumentSerif(
                              color: plaza.accent,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Plaza',
                        style: GoogleFonts.instrumentSerif(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : const Color(0xFF1C1917),
                        ),
                      ),
                    ],
                  ),

                  // Campus selector pill
                  InkWell(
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
                        border: Border.all(color: plaza.borderColor),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.location_on_rounded,
                            size: 14,
                            color: plaza.accent,
                          ),
                          const SizedBox(width: 4),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 130),
                            child: Text(
                              activeCampus.shortName,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : const Color(0xFF1C1917),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 16,
                            color: plaza.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // ── 2. Editorial Headlines ──
              Text(
                'Everything around your campus',
                textAlign: TextAlign.center,
                style: GoogleFonts.instrumentSerif(
                  fontSize: 36,
                  height: 1.12,
                  fontWeight: FontWeight.w400,
                  color: isDark ? Colors.white : const Color(0xFF1C1917),
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  'The all-in-one super-app for ${activeCampus.name}. Find verified hostels, trade safely, attend events, and connect with peers.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: plaza.textSecondary,
                    fontSize: 14,
                    height: 1.45,
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // ── 3. Visual Hero Banner with Floating Trust Badges ──
              Container(
                height: 190,
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.08),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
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
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              plaza.accent.withValues(alpha: 0.25),
                              plaza.surfaceColor,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: Center(
                          child: Icon(
                            Icons.school_rounded,
                            size: 72,
                            color: plaza.accent,
                          ),
                        ),
                      ),
                    ),
                    // Gradient overlay
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.65),
                          ],
                        ),
                      ),
                    ),
                    // Floating badges on banner
                    Positioned(
                      top: 14,
                      left: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.verified_rounded, size: 14, color: Color(0xFF22C55E)),
                            SizedBox(width: 5),
                            Text(
                              'Verified Student Community',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 14,
                      left: 14,
                      right: 14,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.shield_rounded, size: 16, color: Colors.amber),
                              const SizedBox(width: 6),
                              Text(
                                '${activeCampus.shortName} Safe Meetup Zones',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: plaza.accent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Multi-Campus',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // ── 4. Interactive Feature Highlights Tabs ──
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: List.generate(_features.length, (index) {
                    final feat = _features[index];
                    final isSelected = _activeFeatureIndex == index;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        selected: isSelected,
                        onSelected: (val) {
                          if (val) {
                            HapticFeedback.selectionClick();
                            setState(() => _activeFeatureIndex = index);
                          }
                        },
                        selectedColor: plaza.accent,
                        backgroundColor: plaza.surfaceColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: isSelected ? plaza.accent : plaza.borderColor,
                          ),
                        ),
                        avatar: Icon(
                          feat['icon'] as IconData,
                          size: 16,
                          color: isSelected ? Colors.white : plaza.textSecondary,
                        ),
                        label: Text(
                          feat['title'] as String,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? Colors.white
                                : (isDark ? Colors.white70 : const Color(0xFF1C1917)),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),

              const SizedBox(height: 12),

              // Active feature preview card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: plaza.surfaceColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: plaza.borderColor),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: (_features[_activeFeatureIndex]['color'] as Color)
                            .withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        _features[_activeFeatureIndex]['icon'] as IconData,
                        color: _features[_activeFeatureIndex]['color'] as Color,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                _features[_activeFeatureIndex]['title'] as String,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: (_features[_activeFeatureIndex]['color'] as Color)
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  _features[_activeFeatureIndex]['highlight'] as String,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: _features[_activeFeatureIndex]['color'] as Color,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _features[_activeFeatureIndex]['desc'] as String,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.35,
                              color: plaza.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              // ── 5. Action Buttons ──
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
                      fontWeight: FontWeight.w700,
                      fontSize: 15.5,
                      color: isDark ? Colors.white : const Color(0xFF1C1917),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Guest exploration link
              TextButton.icon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  context.push('/explore');
                },
                icon: Icon(
                  Icons.explore_outlined,
                  size: 16,
                  color: plaza.accent,
                ),
                label: Text(
                  'Explore Campus as Guest',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: plaza.accent,
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // ── 6. Legal Terms & Corporate Registration Footer ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'By continuing, you agree to our ',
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
                      ' and ',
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
                    color: plaza.surfaceColor.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: plaza.borderColor.withValues(alpha: 0.5)),
                  ),
                  child: Text(
                    'A product of BT-LINKS CYBER VENTURES • RC/BN: 8626419 • TIN: 33363106-0001',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.4,
                      color: plaza.textSecondary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
          ),
        ),
      ),
    );
  }
}
