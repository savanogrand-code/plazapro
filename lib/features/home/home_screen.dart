import 'package:plaza/features/sections/sections.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_colors.dart';
import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'package:plaza/features/auth/models/user_profile.dart';

import '../housing/providers/housing_provider.dart';
import '../housing/models/housing_listing.dart';
import '../marketplace/providers/marketplace_provider.dart';
import '../marketplace/models/marketplace_listing.dart';
import '../food/providers/food_provider.dart';
import '../food/models/food_model.dart';
import '../academics/providers/academic_provider.dart';
import '../academics/models/academic_material.dart';
import '../favorites/providers/favorites_provider.dart';
import '../notifications/providers/notification_provider.dart';
import '../../core/providers/campus_provider.dart';
import '../../core/utils/currency_helper.dart';

import '../../shared/widgets/campus_listing_card.dart';
import '../../shared/widgets/campus_section_header.dart';
import '../../shared/widgets/campus_skeleton.dart';
import '../../shared/widgets/campus_switcher_sheet.dart';
import '../../shared/widgets/plaza_image.dart';
import '../../shared/widgets/plaza_avatar.dart';
import '../../shared/widgets/plaza_error_view.dart';
import '../../shared/widgets/keep_alive_wrapper.dart';
import '../../shared/widgets/video_tour_player.dart';
import 'widgets/campus_announcement_banner.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _showLaunchBanner = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final profile = ref.watch(userProfileProvider).value;
    final rawName = profile?.fullName?.trim();
    final firstName = (rawName != null && rawName.isNotEmpty) ? rawName.split(' ').first : null;
    final greetingTime = DateTime.now().hour < 12
        ? 'morning'
        : DateTime.now().hour < 17
            ? 'afternoon'
            : 'evening';
    final greetingTitle = 'Good $greetingTime${firstName != null && firstName.isNotEmpty ? ', $firstName' : ''}';

    final housingAsync = ref.watch(featuredHousingProvider);
    final foodAsync = ref.watch(foodFeedProvider);
    final marketAsync = ref.watch(trendingMarketplaceProvider);
    final academicAsync = ref.watch(academicMaterialsFeedProvider);

    return Scaffold(
      backgroundColor: plaza.bg,
      body: RefreshIndicator(
        color: plaza.accent,
        onRefresh: () async {
          ref.read(featuredHousingProvider.notifier).refresh();
          ref.invalidate(foodFeedProvider);
          ref.read(trendingMarketplaceProvider.notifier).refresh();
          ref.invalidate(academicMaterialsFeedProvider);
        },
        child: CustomScrollView(
          cacheExtent: 1800.0,
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            // ── 1. Compact Personalized App Bar ──
            SliverAppBar(
              floating: true,
              pinned: true,
              backgroundColor: plaza.bg,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              automaticallyImplyLeading: false,
              titleSpacing: AppSpacing.lg,
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    greetingTitle,
                    style: GoogleFonts.dmSerifDisplay(
                      fontSize: 22,
                      fontWeight: FontWeight.w400,
                      color: isDark ? Colors.white : const Color(0xFF1E1E1E),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Consumer(
                    builder: (context, ref, _) {
                      final activeCampus = ref.watch(activeCampusProvider);
                      return InkWell(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          CampusSwitcherSheet.show(context);
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.only(top: 2),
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
                              const SizedBox(width: 5),
                              Text(
                                activeCampus.shortName,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: plaza.accent,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(Icons.keyboard_arrow_down_rounded, size: 15, color: plaza.accent),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
              actions: [
                Consumer(
                  builder: (context, ref, child) {
                    final unreadCount = ref.watch(unreadNotificationCountProvider);
                    return IconButton(
                      icon: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          const Icon(Icons.notifications_outlined, size: 22),
                          if (unreadCount > 0)
                            Positioned(
                              top: -2,
                              right: -2,
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: plaza.accent,
                                  shape: BoxShape.circle,
                                ),
                                constraints: const BoxConstraints(
                                  minWidth: 15,
                                  minHeight: 15,
                                ),
                                child: Text(
                                  unreadCount > 9 ? '9+' : '$unreadCount',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 8,
                                    fontWeight: FontWeight.w900,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                        ],
                      ),
                      tooltip: 'Notifications',
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        context.push('/notifications');
                      },
                    );
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.map_outlined, size: 22),
                  tooltip: 'Campus Map',
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    context.push('/map');
                  },
                ),
                GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    context.push('/profile');
                  },
                  child: Container(
                    margin: const EdgeInsets.only(right: AppSpacing.lg),
                    child: PlazaAvatar(
                      avatarUrl: profile?.avatarUrl,
                      name: profile?.fullName,
                      radius: 17,
                      isVerified: profile?.isVerified ?? false,
                    ),
                  ),
                ),
              ],
            ),

            // ── 2. Breathable Search Bar ──
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: 6,
                ),
                child: InkWell(
                  onTap: () => context.push('/search'),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.md,
                    ),
                    decoration: BoxDecoration(
                      color: plaza.surfaceColor,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: plaza.borderColor),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.2 : 0.03,
                          ),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.search_rounded,
                          color: plaza.accent,
                          size: 20,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            'Search for hostels, items, services...',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: plaza.textSecondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Icon(
                          Icons.tune_rounded,
                          size: 18,
                          color: plaza.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // ── 2.3 Post-Launch Celebration Banner ──
            Consumer(
              builder: (context, ref, _) {
                final activeCampus = ref.watch(activeCampusProvider);
                return SliverToBoxAdapter(
                  child: _buildPostLaunchHeroCard(
                    context,
                    isDark,
                    plaza,
                    activeCampus.shortName,
                  ),
                );
              },
            ),

            // ── 2.5 Verification Prompt Banner (Unverified / Pending) ──
            SliverToBoxAdapter(
              child: _buildVerificationPromptBanner(
                context,
                profile,
                plaza,
                isDark,
              ),
            ),

            // ── 3. Live Broadcast Announcement ──
            const SliverToBoxAdapter(child: CampusAnnouncementBanner()),

            // ── 4. 1-Row Compact Campus Hub (8 Modules) ──
            SliverToBoxAdapter(child: _buildCampusHubBar(context, isDark)),

            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.sm)),

            // ── 5. Featured Lodges & Hostels ──
            _buildSectionHeader(
              'Trending Hostels',
              () => context.push('/housing'),
            ),
            SliverToBoxAdapter(
              child: housingAsync.when(
                loading: () => SizedBox(
                  height: 255,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                    ),
                    scrollDirection: Axis.horizontal,
                    itemCount: 3,
                    separatorBuilder: (context, index) =>
                        const SizedBox(width: AppSpacing.md),
                    itemBuilder: (context, index) => const SizedBox(
                      width: 280,
                      child: CampusListingCardSkeleton(),
                    ),
                  ),
                ),
                error: (e, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Unable to load hostels right now.',
                          style: TextStyle(
                            color: Theme.of(context).brightness == Brightness.dark
                                ? Colors.white70
                                : Colors.black54,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: () => ref.read(featuredHousingProvider.notifier).refresh(),
                          icon: const Icon(Icons.refresh, size: 16),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ),
                data: (listings) {
                  if (listings.isEmpty) return const SizedBox.shrink();
                  return SizedBox(
                    height: 255,
                    child: ListView.separated(
                      cacheExtent: 1200.0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                      ),
                      scrollDirection: Axis.horizontal,
                      itemCount: listings.length > 12 ? 12 : listings.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(width: AppSpacing.md),
                      itemBuilder: (context, index) =>
                          _FeaturedHousingCard(listing: listings[index]),
                    ),
                  );
                },
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 14)),

            // ── 5.3 Virtual Lodge Video Tours ──
            _buildVideoToursSection(housingAsync, isDark, plaza),

            // ── 5.5 Daily Campus Food & Bites ──
            _buildDailyFoodBitesSection(foodAsync, isDark, plaza),

            const SliverToBoxAdapter(child: SizedBox(height: 14)),

            // ── 6. Trending Marketplace Deals ──
            _buildSectionHeader(
              'Trending Marketplace Items',
              () => context.push('/marketplace'),
            ),
            _buildMarketplaceSliverGrid(marketAsync, isDark, plaza),

            const SliverToBoxAdapter(child: SizedBox(height: 14)),

            // ── 6.5 Academics Vault & Past Questions Spotlight ──
            _buildAcademicsVaultSpotlight(context, academicAsync, isDark, plaza),

            // ── 7. Campus Super-Hub Quick Links ──
            _buildCampusQuickLinksSection(context, isDark, plaza),
          ],
        ),
      ),
    );
  }

  Widget _buildPostLaunchHeroCard(
    BuildContext context,
    bool isDark,
    PlazaThemeExtension plaza,
    String campusShortName,
  ) {
    if (!_showLaunchBanner) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 4,
      ),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark
                ? [
                    const Color(0xFF241B10),
                    const Color(0xFF17130E),
                  ]
                : [
                    const Color(0xFFFFF8EE),
                    const Color(0xFFF9EEDD),
                  ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: plaza.accent.withValues(alpha: isDark ? 0.35 : 0.4),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: plaza.accent.withValues(alpha: isDark ? 0.15 : 0.08),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: plaza.accent.withValues(alpha: 0.18),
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
                      const SizedBox(width: 5),
                      Text(
                        'NOW LIVE · Nov 9th Milestone',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: isDark ? CampusColors.amberLight : CampusColors.amber,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() => _showLaunchBanner = false);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      size: 14,
                      color: plaza.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Plaza is Officially Live at $campusShortName! 🎉',
              style: GoogleFonts.instrumentSerif(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                height: 1.15,
                color: isDark ? Colors.white : const Color(0xFF1C1917),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Verified student lodges, gate-delivery kitchens, 0% peer marketplace & past questions — 100% scam-free.',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: plaza.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _buildQuickActionPill(
                    icon: Icons.apartment_rounded,
                    label: 'Explore Lodges',
                    color: const Color(0xFF2563EB),
                    onTap: () => context.push('/housing'),
                    isDark: isDark,
                  ),
                  const SizedBox(width: 8),
                  _buildQuickActionPill(
                    icon: Icons.restaurant_rounded,
                    label: 'Order Food',
                    color: const Color(0xFFDC2626),
                    onTap: () => context.push('/food'),
                    isDark: isDark,
                  ),
                  const SizedBox(width: 8),
                  _buildQuickActionPill(
                    icon: Icons.add_circle_outline_rounded,
                    label: 'Sell an Item',
                    color: const Color(0xFFD97706),
                    onTap: () => context.push('/create-marketplace-listing'),
                    isDark: isDark,
                  ),
                  const SizedBox(width: 8),
                  _buildQuickActionPill(
                    icon: Icons.menu_book_rounded,
                    label: 'Study Vault',
                    color: const Color(0xFF059669),
                    onTap: () => context.push('/academics'),
                    isDark: isDark,
                  ),
                  const SizedBox(width: 8),
                  _buildQuickActionPill(
                    icon: Icons.people_outline_rounded,
                    label: 'Roommates',
                    color: const Color(0xFF0D9488),
                    onTap: () => context.push('/roommates'),
                    isDark: isDark,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionPill({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: isDark ? 0.18 : 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: color.withValues(alpha: isDark ? 0.35 : 0.25),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVerificationPromptBanner(
    BuildContext context,
    UserProfile? profile,
    PlazaThemeExtension plaza,
    bool isDark,
  ) {
    if (profile == null || profile.isVerified) {
      return const SizedBox.shrink();
    }

    final isPending = profile.verificationStatus == 'pending';
    const accentGold = Color(0xFFD4A574);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 4,
      ),
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          context.push('/verification');
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isPending
                  ? (isDark
                      ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                      : [const Color(0xFFF1F5F9), const Color(0xFFE2E8F0)])
                  : (isDark
                      ? [const Color(0xFF241B10), const Color(0xFF1A130B)]
                      : [const Color(0xFFFDF8F3), const Color(0xFFF7ECE0)]),
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isPending
                  ? Colors.blue.withValues(alpha: 0.3)
                  : accentGold.withValues(alpha: 0.35),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isPending
                      ? Colors.blue.withValues(alpha: 0.15)
                      : accentGold.withValues(alpha: 0.15),
                ),
                child: Icon(
                  isPending
                      ? Icons.hourglass_top_rounded
                      : Icons.verified_user_outlined,
                  color: isPending ? Colors.blue : accentGold,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          isPending
                              ? 'Verification in Review'
                              : 'Verify Student Identity',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : const Color(0xFF1C1917),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: isPending
                                ? Colors.blue.withValues(alpha: 0.15)
                                : accentGold.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isPending ? 'Pending' : '+50 Pts',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: isPending ? Colors.blue : accentGold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isPending
                          ? 'Moderators are reviewing your ID. Full access unlocking soon.'
                          : 'Unlock seller privileges & roommate matching on campus.',
                      style: TextStyle(
                        fontSize: 11,
                        color: plaza.textSecondary,
                        height: 1.25,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 13,
                color: isPending ? Colors.blue : accentGold,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCampusHubBar(BuildContext context, bool isDark) {
    final modules = <Map<String, Object>>[
      {
        'label': 'Food',
        'section': 'food',
        'icon': Icons.restaurant_rounded,
        'route': '/food',
        'color': const Color(0xFFDC2626),
      },
      {
        'label': 'Housing',
        'section': 'housing',
        'icon': Icons.home_outlined,
        'route': '/housing',
        'color': const Color(0xFF2563EB),
      },
      {
        'label': 'Market',
        'section': 'market',
        'icon': Icons.storefront_outlined,
        'route': '/marketplace',
        'color': const Color(0xFFD97706),
      },
      {
        'label': 'Study',
        'icon': Icons.menu_book_outlined,
        'route': '/academics',
        'color': const Color(0xFF059669),
      },
      {
        'label': 'Roommates',
        'section': 'roommates',
        'icon': Icons.people_outline_rounded,
        'route': '/roommates',
        'color': const Color(0xFF0D9488),
      },
      {
        'label': 'Events',
        'section': 'events',
        'icon': Icons.event_outlined,
        'route': '/events',
        'color': const Color(0xFF7C3AED),
      },
      {
        'label': 'Services',
        'section': 'services',
        'icon': Icons.handyman_outlined,
        'route': '/services',
        'color': const Color(0xFF0284C7),
      },
      {
        'label': 'Campus Map',
        'icon': Icons.map_outlined,
        'route': '/map',
        'color': const Color(0xFF00838F),
      },
    ];
    // Sections an admin closed are left out; ones on the way say so
    final sections = ref.watch(sectionsProvider).value ?? const <String, SectionInfo>{};
    modules.removeWhere((m) => sections[m['section']]?.status == 'off' && !sections[m['section']]!.canSee);
    for (final m in modules) {
      final info = sections[m['section']];
      if (info != null && !info.canSee && info.status != 'on') m['comingSoon'] = true;
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 6,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List.generate(modules.length, (index) {
          final m = modules[index];
          final icon = m['icon'] as IconData;
          final label = m['label'] as String;
          final route = m['route'] as String;
          final color = m['color'] as Color;
          final isComingSoon = m['comingSoon'] as bool? ?? false;

          return Padding(
            padding: EdgeInsets.only(
              right: index < modules.length - 1 ? 16.0 : 0.0,
            ),
            child: _AnimatedHubTile(
              index: index,
              label: label,
              icon: icon,
              color: color,
              isDark: isDark,
              isComingSoon: isComingSoon,
              onTap: () {
                HapticFeedback.lightImpact();
                if (isComingSoon && route != '/food') { // the food page also takes kitchen registrations
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('$label is coming soon!'),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                } else {
                  context.push(route);
                }
              },
            ),
          );
        }),
      ),
    );
  }

  Widget _buildVideoToursSection(
    AsyncValue<List<HousingListing>> housingAsync,
    bool isDark,
    PlazaThemeExtension plaza,
  ) {
    return housingAsync.maybeWhen(
      data: (listings) {
        final videoListings = listings
            .where((l) => l.videoUrl != null && l.videoUrl!.isNotEmpty)
            .toList();
        if (videoListings.isEmpty) return const SliverToBoxAdapter(child: SizedBox.shrink());

        return SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CampusSectionHeader(
                title: 'Virtual Lodge Video Tours 🎥',
                seeAllLabel: 'See all',
                onSeeAll: () => context.push('/housing'),
                padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 8, AppSpacing.lg, 8),
              ),
              SizedBox(
                height: 195,
                child: ListView.separated(
                  cacheExtent: 1200.0,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                  scrollDirection: Axis.horizontal,
                  itemCount: videoListings.take(8).length,
                  separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.md),
                  itemBuilder: (context, index) {
                    final item = videoListings[index];
                    return _HomeVideoTourCard(listing: item);
                  },
                ),
              ),
              const SizedBox(height: 14),
            ],
          ),
        );
      },
      orElse: () => const SliverToBoxAdapter(child: SizedBox.shrink()),
    );
  }

  Widget _buildDailyFoodBitesSection(
    AsyncValue<List<FoodItem>> foodAsync,
    bool isDark,
    PlazaThemeExtension plaza,
  ) {
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CampusSectionHeader(
            title: 'Campus Food & Bites 🍲',
            seeAllLabel: 'Order now',
            onSeeAll: () => context.push('/food'),
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 8, AppSpacing.lg, 8),
          ),
          foodAsync.when(
            loading: () => SizedBox(
              height: 205,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                scrollDirection: Axis.horizontal,
                itemCount: 3,
                separatorBuilder: (context, index) => const SizedBox(width: AppSpacing.md),
                itemBuilder: (context, index) => const SizedBox(
                  width: 200,
                  child: CampusListingCardSkeleton(),
                ),
              ),
            ),
            error: (e, _) => const SizedBox.shrink(),
            data: (items) {
              if (items.isEmpty) return const SizedBox.shrink();
              final display = items.take(12).toList();
              return SizedBox(
                height: 215,
                child: ListView.separated(
                  cacheExtent: 1200.0,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                  scrollDirection: Axis.horizontal,
                  itemCount: display.length,
                  separatorBuilder: (context, index) => const SizedBox(width: AppSpacing.md),
                  itemBuilder: (context, index) {
                    return _HomeFoodCard(item: display[index]);
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildAcademicsVaultSpotlight(
    BuildContext context,
    AsyncValue<List<AcademicMaterial>> academicAsync,
    bool isDark,
    PlazaThemeExtension plaza,
  ) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 4),
        child: InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            context.push('/academics');
          },
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                    : [const Color(0xFFF0FDF4), const Color(0xFFDCFCE7)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Colors.green.withValues(alpha: isDark ? 0.35 : 0.3),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.green.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.school_rounded, color: Colors.green, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text(
                                'Academics Vault',
                                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.green,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  '100% FREE',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Download FULAFIA past questions & lecture slides offline.',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.green),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _buildCoursePill('GST 111', isDark),
                    _buildCoursePill('CSC 201', isDark),
                    _buildCoursePill('MTH 112', isDark),
                    _buildCoursePill('CHM 101', isDark),
                    _buildCoursePill('BIO 101', isDark),
                    _buildCoursePill('PHY 111', isDark),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCoursePill(String code, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? Colors.black38 : Colors.white.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.withValues(alpha: 0.25)),
      ),
      child: Text(
        code,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: isDark ? Colors.white : Colors.green.shade900,
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, VoidCallback onSeeAll) {
    return SliverToBoxAdapter(
      child: CampusSectionHeader(
        title: title,
        onSeeAll: onSeeAll,
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 12, AppSpacing.lg, 8),
      ),
    );
  }

  Widget _buildMarketplaceSliverGrid(
    AsyncValue<List<MarketplaceListing>> marketAsync,
    bool isDark,
    PlazaThemeExtension plaza,
  ) {
    final screenWidth = MediaQuery.of(context).size.width;
    final marketCrossAxisCount = screenWidth > 900 ? 4 : (screenWidth > 600 ? 3 : 2);
    final marketChildAspectRatio = screenWidth > 900 ? 0.76 : (screenWidth > 600 ? 0.72 : 0.68);

    return marketAsync.when(
      loading: () => SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        sliver: SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: marketCrossAxisCount,
            crossAxisSpacing: AppSpacing.md,
            mainAxisSpacing: AppSpacing.md,
            childAspectRatio: marketChildAspectRatio,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, index) => const CampusListingCardSkeleton(),
            childCount: 4,
          ),
        ),
      ),
      error: (e, _) => SliverToBoxAdapter(
        child: PlazaErrorView(
          message: 'Unable to load marketplace items right now.',
          onRetry: () =>
              ref.read(trendingMarketplaceProvider.notifier).refresh(),
        ),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const SliverToBoxAdapter(
            child: SizedBox(
              height: 160,
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'No marketplace items yet.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              ),
            ),
          );
        }

        final displayItems = items.take(16).toList();

        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: marketCrossAxisCount,
              crossAxisSpacing: AppSpacing.md,
              mainAxisSpacing: AppSpacing.md,
              childAspectRatio: marketChildAspectRatio,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                return _MarketplaceMiniCard(listing: displayItems[index]);
              },
              childCount: displayItems.length,
            ),
          ),
        );
      },
    );
  }

  Widget _buildCampusQuickLinksSection(
    BuildContext context,
    bool isDark,
    PlazaThemeExtension plaza,
  ) {
    final links = [
      {
        'title': 'Roommates',
        'subtitle': 'Find verified flatmates',
        'icon': Icons.people_alt_rounded,
        'route': '/roommates',
        'color': const Color(0xFF6A1B9A),
      },
      {
        'title': 'Past Questions',
        'subtitle': 'Study packs & slides',
        'icon': Icons.menu_book_rounded,
        'route': '/academics',
        'color': const Color(0xFF1565C0),
      },
      {
        'title': 'Events',
        'subtitle': 'Shows & dinners',
        'icon': Icons.confirmation_number_rounded,
        'route': '/events',
        'color': const Color(0xFFD81B60),
      },
      {
        'title': 'Campus Map',
        'subtitle': 'Explore landmarks',
        'icon': Icons.map_rounded,
        'route': '/map',
        'color': const Color(0xFF107C41),
      },
    ];

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 20, AppSpacing.lg, 120),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF161514) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDark ? Colors.white10 : const Color(0xFFE9E1D5),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.hub_rounded, color: plaza.accent, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'Campus Super-Hub',
                        style: GoogleFonts.instrumentSerif(
                          fontSize: 22,
                          fontWeight: FontWeight.normal,
                          color: isDark ? Colors.white : const Color(0xFF1C1917),
                        ),
                      ),
                    ],
                  ),
                  InkWell(
                    onTap: () => context.push('/explore'),
                    child: Row(
                      children: [
                        Text(
                          'Explore all',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: plaza.accent,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(Icons.chevron_right_rounded, size: 16, color: plaza.accent),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: MediaQuery.of(context).size.width > 400 ? 2.2 : 1.95,
                children: links.map((link) {
                  final color = link['color'] as Color;
                  return InkWell(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      context.push(link['route'] as String);
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white.withValues(alpha: 0.04) : plaza.bg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isDark ? Colors.white10 : plaza.borderColor,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(link['icon'] as IconData, color: color, size: 18),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  link['title'] as String,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  link['subtitle'] as String,
                                  style: TextStyle(color: plaza.textSecondary, fontSize: 10),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnimatedHubTile extends StatefulWidget {
  final int index;
  final String label;
  final IconData icon;
  final Color color;
  final bool isDark;
  final bool isComingSoon;
  final VoidCallback onTap;

  const _AnimatedHubTile({
    required this.index,
    required this.label,
    required this.icon,
    required this.color,
    required this.isDark,
    this.isComingSoon = false,
    required this.onTap,
  });

  @override
  State<_AnimatedHubTile> createState() => _AnimatedHubTileState();
}

class _AnimatedHubTileState extends State<_AnimatedHubTile>
    with SingleTickerProviderStateMixin {
  late AnimationController _springController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _springController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 90),
      reverseDuration: const Duration(milliseconds: 160),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.88).animate(
      CurvedAnimation(parent: _springController, curve: Curves.easeInOutBack),
    );
  }

  @override
  void dispose() {
    _springController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Staggered cascade entrance on load
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 300 + (widget.index * 45)),
      curve: Curves.easeOutBack,
      builder: (context, animValue, child) {
        return Opacity(
          opacity: animValue.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1.0 - animValue) * 16),
            child: child,
          ),
        );
      },
      child: GestureDetector(
        onTapDown: (_) => _springController.forward(),
        onTapUp: (_) {
          _springController.reverse();
          widget.onTap();
        },
        onTapCancel: () => _springController.reverse(),
        child: ScaleTransition(
          scale: _scaleAnimation,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: widget.isDark
                      ? widget.color.withValues(alpha: 0.16)
                      : widget.color.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: widget.color.withValues(
                      alpha: widget.isDark ? 0.35 : 0.25,
                    ),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: widget.color.withValues(
                        alpha: widget.isDark ? 0.22 : 0.08,
                      ),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Icon(
                  widget.icon,
                  size: 24,
                  color: widget.color.withValues(alpha: widget.isComingSoon ? 0.45 : 1),
                ),
              ),
              const SizedBox(height: 7),
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: widget.isDark
                      ? Colors.white.withValues(alpha: 0.9)
                      : const Color(0xFF1C1917),
                ),
              ),
              if (widget.isComingSoon) Text('Soon', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: widget.isDark ? Colors.white70 : const Color(0xFF57534E))),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeaturedHousingCard extends ConsumerWidget {
  final HousingListing listing;
  const _FeaturedHousingCard({required this.listing});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSaved = ref.watch(isFavoriteProvider(listing.id));
    final photoUrl = listing.photos.isNotEmpty ? listing.photos.first : '';
    final rentPeriodSuffix = listing.rentPeriod.toLowerCase().contains('year')
        ? '/ yr'
        : '/ ${listing.rentPeriod}';

    return SizedBox(
      width: 280,
      child: CampusListingCard(
        imageUrl: photoUrl,
        category: PlazaImageCategory.housing,
        title: listing.title,
        price: PlazaCurrency.format(listing.rentAmount),
        pricePeriod: rentPeriodSuffix,
        location: listing.address ?? 'Campus Gate, Lafia',
        isVerified: listing.isVerified,
        isSaved: isSaved,
        badge: listing.isFeatured ? 'Featured' : null,
        onTap: () => context.push('/listing/${listing.id}', extra: listing),
        onSave: () {
          HapticFeedback.lightImpact();
          ref
              .read(toggleFavoriteControllerProvider.notifier)
              .toggleSimple(listing.id, 'housing');
        },
      ),
    );
  }
}

class _MarketplaceMiniCard extends ConsumerWidget {
  final MarketplaceListing listing;
  const _MarketplaceMiniCard({required this.listing});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSaved = ref.watch(isFavoriteProvider(listing.id));
    final photoUrl = listing.photos.isNotEmpty ? listing.photos.first : '';

    return CampusListingCard(
      imageUrl: photoUrl,
      category: PlazaImageCategory.marketplace,
      title: listing.title,
      price: PlazaCurrency.format(listing.price),
      isSaved: isSaved,
      isSold: listing.status == 'sold',
      badge: listing.condition.isNotEmpty ? listing.condition : null,
      aspectRatio: 1.0,
      onTap: () => context.push('/marketplace/${listing.id}', extra: listing),
      onSave: () {
        HapticFeedback.lightImpact();
        ref
            .read(toggleFavoriteControllerProvider.notifier)
            .toggleSimple(listing.id, 'marketplace');
      },
    );
  }
}

class _HomeFoodCard extends StatelessWidget {
  final FoodItem item;

  const _HomeFoodCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final plaza = context.plaza;

    return KeepAliveWrapper(
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          context.push('/food');
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: 195,
          decoration: BoxDecoration(
            color: plaza.surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: plaza.borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                    child: PlazaImage(
                      imageUrl: item.photoUrl,
                      width: 195,
                      height: 115,
                      memCacheWidth: 400,
                      category: PlazaImageCategory.food,
                      fallbackLabel: item.name,
                    ),
                  ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.bolt_rounded, color: Colors.amberAccent, size: 12),
                          const SizedBox(width: 3),
                          Text(
                            item.prepTime,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.kitchenName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: plaza.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          PlazaCurrency.format(item.price),
                          style: TextStyle(
                            color: plaza.accent,
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: plaza.accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Order',
                            style: TextStyle(
                              color: plaza.accent,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeVideoTourCard extends StatelessWidget {
  final HousingListing listing;
  const _HomeVideoTourCard({required this.listing});

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final posterUrl = listing.photos.isNotEmpty ? listing.photos.first : null;

    return KeepAliveWrapper(
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          VideoTourPlayer.show(
            context,
            listing.videoUrl!,
            title: listing.title,
            posterUrl: posterUrl,
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: 230,
          decoration: BoxDecoration(
            color: plaza.surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: plaza.borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              PlazaImage(
                imageUrl: posterUrl,
                fit: BoxFit.cover,
                category: PlazaImageCategory.housing,
                fallbackLabel: listing.title,
              ),
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black87],
                    stops: [0.35, 1.0],
                  ),
                ),
              ),
              Center(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blueAccent.withValues(alpha: 0.9),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.blueAccent.withValues(alpha: 0.5),
                        blurRadius: 14,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 26),
                ),
              ),
              Positioned(
                bottom: 10,
                left: 12,
                right: 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.redAccent,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'VIDEO TOUR',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 8,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      listing.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      PlazaCurrency.compact(listing.rentAmount, period: 'yr'),
                      style: const TextStyle(
                        color: Colors.amberAccent,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
