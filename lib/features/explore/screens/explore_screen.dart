import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import '../../../core/theme/campus_colors.dart';
import '../../../core/theme/campus_shadows.dart';
import '../../../core/theme/campus_typography.dart';
import '../../../core/theme/campus_spacing.dart';
import '../../../shared/widgets/campus_card.dart';
import '../../../shared/widgets/campus_section_header.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/shared/widgets/plaza_image.dart';
import 'package:plaza/shared/widgets/plaza_skeleton.dart';
import 'package:plaza/shared/widgets/campus_switcher_sheet.dart';
import '../../../features/housing/providers/housing_provider.dart';
import '../../../features/housing/models/housing_listing.dart';
import '../../../features/marketplace/providers/marketplace_provider.dart';
import '../../../features/marketplace/models/marketplace_listing.dart';
import '../../../features/academics/providers/academic_provider.dart';
import '../../../features/academics/models/academic_material.dart';
import '../../../features/events/providers/event_provider.dart';
import '../../../features/food/providers/food_provider.dart';
import '../../../features/food/models/food_model.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../shared/widgets/keep_alive_wrapper.dart';
import '../../../shared/widgets/video_tour_player.dart';
import '../../../core/utils/currency_helper.dart';

class ExploreScreen extends ConsumerWidget {
  const ExploreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeCampus = ref.watch(activeCampusProvider);
    final housingListingsAsync = ref.watch(listingsProvider);
    final marketplaceListingsAsync = ref.watch(marketplaceListingsProvider((query: '', category: 'All')));
    final studyMaterialsAsync = ref.watch(academicMaterialsFeedProvider);
    final eventsAsync = ref.watch(eventsFeedProvider);
    final foodAsync = ref.watch(foodFeedProvider);

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        automaticallyImplyLeading: false,
        titleSpacing: AppSpacing.lg,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Explore Campus Hub',
              style: GoogleFonts.dmSerifDisplay(
                fontSize: 24,
                fontWeight: FontWeight.w400,
                color: isDark ? Colors.white : const Color(0xFF1E1E1E),
              ),
            ),
            InkWell(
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
                    Icon(Icons.location_on_rounded, size: 13, color: plaza.accent),
                    const SizedBox(width: 3),
                    Text(
                      activeCampus.name,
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
            ),
          ],
        ),
        actions: [
          if (ref.watch(authUserProvider).value == null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: TextButton(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  context.push('/signup');
                },
                style: TextButton.styleFrom(
                  backgroundColor: plaza.accent.withValues(alpha: 0.12),
                  foregroundColor: plaza.accent,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                child: const Text(
                  'Sign In',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.map_outlined, size: 22),
            tooltip: 'Campus Map',
            onPressed: () {
              HapticFeedback.lightImpact();
              context.push('/map');
            },
          ),
          IconButton(
            icon: const Icon(Icons.notifications_outlined, size: 22),
            tooltip: 'Notifications',
            onPressed: () {
              HapticFeedback.lightImpact();
              context.push('/notifications');
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(listingsProvider);
          ref.invalidate(marketplaceListingsProvider((query: '', category: 'All')));
          ref.invalidate(academicMaterialsFeedProvider);
          ref.invalidate(eventsFeedProvider);
          ref.invalidate(foodFeedProvider);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Search Bar Trigger
            GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                context.push('/search');
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: plaza.surfaceColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: plaza.borderColor),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Icon(Icons.search_rounded, size: 20, color: plaza.textSecondary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Search hostels, textbooks, past questions...',
                        style: TextStyle(
                          fontSize: 14,
                          color: plaza.textSecondary.withValues(alpha: 0.8),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: plaza.accent.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(Icons.tune_rounded, size: 16, color: plaza.accent),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // 2. Campus Pillars Grid (6 Core Categories)
            Text(
              'CAMPUS PILLARS',
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 1.1,
                fontWeight: FontWeight.w800,
                color: plaza.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: MediaQuery.of(context).size.width > 900
                  ? 5
                  : (MediaQuery.of(context).size.width > 600 ? 4 : 3),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: MediaQuery.of(context).size.width > 600 ? 1.25 : 0.88,
              children: [
                _buildCategoryTile(
                  context,
                  title: 'Hostels',
                  subtitle: 'Lodges & Flats',
                  icon: Icons.home_outlined,
                  route: '/housing',
                  color: const Color(0xFFE89005),
                ),
                _buildCategoryTile(
                  context,
                  title: 'Marketplace',
                  subtitle: 'Student Trades',
                  icon: Icons.shopping_bag_outlined,
                  route: '/marketplace',
                  color: const Color(0xFF2E7D32),
                ),
                _buildCategoryTile(
                  context,
                  title: 'Food & Dining',
                  subtitle: 'Campus Kitchens',
                  icon: Icons.lunch_dining_outlined,
                  route: '/food',
                  color: const Color(0xFFE65100),
                ),
                _buildCategoryTile(
                  context,
                  title: 'Academics',
                  subtitle: 'Past Questions',
                  icon: Icons.menu_book_outlined,
                  route: '/academics',
                  color: const Color(0xFF1565C0),
                ),
                _buildCategoryTile(
                  context,
                  title: 'Events',
                  subtitle: 'Tickets & Shows',
                  icon: Icons.confirmation_number_outlined,
                  route: '/events',
                  color: const Color(0xFFD81B60),
                ),
                _buildCategoryTile(
                  context,
                  title: 'Roommates',
                  subtitle: 'Find Matched',
                  icon: Icons.people_outline_rounded,
                  route: '/roommates',
                  color: const Color(0xFF6A1B9A),
                ),
                _buildCategoryTile(
                  context,
                  title: 'Services',
                  subtitle: 'Campus Pros',
                  icon: Icons.handyman_outlined,
                  route: '/services',
                  color: const Color(0xFF00695C),
                ),
                _buildCategoryTile(
                  context,
                  title: 'Campus Map',
                  subtitle: 'Gate & Spots',
                  icon: Icons.map_outlined,
                  route: '/map',
                  color: const Color(0xFF00838F),
                ),
                _buildCategoryTile(
                  context,
                  title: 'Campus Vault',
                  subtitle: 'Saved & Passes',
                  icon: Icons.shield_outlined,
                  route: '/saved',
                  color: const Color(0xFF3F51B5),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // 3. Trending Student Marketplace Deals (Primary Wedge Hero)
            _buildSectionHeader(
              context,
              title: 'Trending on Campus Marketplace',
              actionLabel: 'Browse All Items',
              onTap: () => context.push('/marketplace'),
            ),
            const SizedBox(height: 12),
            marketplaceListingsAsync.when(
              loading: () => SizedBox(
                height: 200,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: 3,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (_, _) => Container(
                    width: 140,
                    decoration: BoxDecoration(
                      color: plaza.surfaceColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: plaza.borderColor),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        PlazaSkeleton(width: 140, height: 100, radius: 0),
                        Padding(
                          padding: EdgeInsets.all(8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              PlazaSkeleton(width: 90, height: 12),
                              SizedBox(height: 6),
                              PlazaSkeleton(width: 60, height: 12),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              error: (err, stack) => const SizedBox.shrink(),
              data: (products) {
                final campusProducts = products
                    .where((p) => p.campusId == activeCampus.id || p.campusId.isEmpty)
                    .toList();
                final otherProducts = products
                    .where((p) => p.campusId != activeCampus.id && p.campusId.isNotEmpty)
                    .toList();
                final displayProducts = campusProducts.length >= 6
                    ? campusProducts
                    : [...campusProducts, ...otherProducts];

                if (displayProducts.isEmpty) {
                  return _buildRichEmptySection(
                    context: context,
                    title: 'No campus items posted for ${activeCampus.shortName} yet',
                    subtitle: 'Sell unused textbooks, electronics, gadgets, or appliances directly to peers.',
                    icon: Icons.storefront_rounded,
                    ctaLabel: 'Post an Item',
                    onTap: () => context.push('/create-marketplace-listing'),
                  );
                }
                return SizedBox(
                  height: 224,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    scrollDirection: Axis.horizontal,
                    cacheExtent: 1200.0,
                    itemCount: displayProducts.take(12).length,
                    separatorBuilder: (context, index) => const SizedBox(width: 14),
                    itemBuilder: (context, index) {
                      final prod = displayProducts[index];
                      return _buildMarketplaceCard(context, prod);
                    },
                  ),
                );
              },
            ),
            const SizedBox(height: 24),

            // 4. Verified Hostels Near Campus Gate
            _buildSectionHeader(
              context,
              title: 'Hostels Near ${activeCampus.shortName} Gate',
              actionLabel: 'See All Lodges',
              onTap: () => context.push('/housing'),
            ),
            const SizedBox(height: 12),
            housingListingsAsync.when(
              loading: () => SizedBox(
                height: 220,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: 3,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (_, _) => Container(
                    width: 170,
                    decoration: BoxDecoration(
                      color: plaza.surfaceColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: plaza.borderColor),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        PlazaSkeleton(width: 170, height: 110, radius: 0),
                        Padding(
                          padding: EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              PlazaSkeleton(width: 120, height: 14),
                              SizedBox(height: 6),
                              PlazaSkeleton(width: 80, height: 12),
                              SizedBox(height: 6),
                              PlazaSkeleton(width: 100, height: 10),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              error: (err, stack) => const SizedBox.shrink(),
              data: (listings) {
                final campusListings = listings
                    .where((l) => l.campusId == activeCampus.id || l.campusId.isEmpty)
                    .toList();
                final otherListings = listings
                    .where((l) => l.campusId != activeCampus.id && l.campusId.isNotEmpty)
                    .toList();
                final displayListings = campusListings.length >= 6
                    ? campusListings
                    : [...campusListings, ...otherListings];

                if (displayListings.isEmpty) {
                  return _buildRichEmptySection(
                    context: context,
                    title: 'No hostels listed for ${activeCampus.shortName} yet',
                    subtitle: 'Be the first student or landlord to list a lodge or self-contain apartment.',
                    icon: Icons.hotel_rounded,
                    ctaLabel: 'List a Hostel',
                    onTap: () => context.push('/create-listing'),
                  );
                }

                final videoListings = displayListings
                    .where((l) => l.videoUrl != null && l.videoUrl!.isNotEmpty)
                    .toList();

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 238,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        scrollDirection: Axis.horizontal,
                        cacheExtent: 1200.0,
                        itemCount: displayListings.take(12).length,
                        separatorBuilder: (context, index) => const SizedBox(width: 14),
                        itemBuilder: (context, index) {
                          final item = displayListings[index];
                          return _buildHousingCard(context, item);
                        },
                      ),
                    ),
                    if (videoListings.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      _buildSectionHeader(
                        context,
                        title: 'Virtual Lodge Video Tours 🎥',
                        actionLabel: 'Watch Tours',
                        onTap: () => context.push('/housing'),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 195,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          cacheExtent: 1200.0,
                          itemCount: videoListings.take(8).length,
                          separatorBuilder: (context, index) => const SizedBox(width: 12),
                          itemBuilder: (context, index) {
                            final item = videoListings[index];
                            return _buildVideoTourExploreCard(context, item);
                          },
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 24),

            // 4.5 Campus Kitchens & Dining
            _buildSectionHeader(
              context,
              title: 'Campus Kitchens & Daily Food 🍲',
              actionLabel: 'Order Food',
              onTap: () => context.push('/food'),
            ),
            const SizedBox(height: 12),
            foodAsync.when(
              loading: () => SizedBox(
                height: 180,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: 3,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (_, _) => Container(
                    width: 150,
                    decoration: BoxDecoration(
                      color: plaza.surfaceColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: plaza.borderColor),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        PlazaSkeleton(width: 150, height: 100, radius: 0),
                        Padding(
                          padding: EdgeInsets.all(8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              PlazaSkeleton(width: 90, height: 12),
                              SizedBox(height: 6),
                              PlazaSkeleton(width: 60, height: 12),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              error: (err, stack) => const SizedBox.shrink(),
              data: (foods) {
                if (foods.isEmpty) return const SizedBox.shrink();
                return SizedBox(
                  height: 195,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    cacheExtent: 1200.0,
                    itemCount: foods.take(10).length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final item = foods[index];
                      return _buildFoodExploreCard(context, item);
                    },
                  ),
                );
              },
            ),
            const SizedBox(height: 24),

            // 5. High-Yield Academic Materials & Past Questions
            _buildSectionHeader(
              context,
              title: 'Exam Study Packs & Handouts',
              actionLabel: 'View Academics',
              onTap: () => context.push('/academics'),
            ),
            const SizedBox(height: 12),
            studyMaterialsAsync.when(
              loading: () => Column(
                children: const [
                  PlazaAcademicSkeletonRow(),
                  PlazaAcademicSkeletonRow(),
                ],
              ),
              error: (err, stack) => const SizedBox.shrink(),
              data: (materials) {
                if (materials.isEmpty) {
                  return _buildRichEmptySection(
                    context: context,
                    title: 'No study materials uploaded for ${activeCampus.shortName} yet',
                    subtitle: 'Share lecture slides, departmental handouts, or past exam solutions.',
                    icon: Icons.school_rounded,
                    ctaLabel: 'Upload Handout / Past Questions',
                    onTap: () => context.push('/upload-material'),
                  );
                }
                return Column(
                  children: materials.take(8).map((mat) => _buildAcademicRow(context, mat)).toList(),
                );
              },
            ),
            const SizedBox(height: 24),

            // 6. Upcoming Campus Events Banner
            eventsAsync.when(
              loading: () => const SizedBox.shrink(),
              error: (err, stack) => const SizedBox.shrink(),
              data: (events) {
                if (events.isEmpty) return const SizedBox.shrink();
                final nextEvent = events.first;
                final dateStr = nextEvent.timeString != null && nextEvent.timeString!.isNotEmpty
                    ? '${DateFormat('MMM d').format(nextEvent.eventDate)} • ${nextEvent.timeString}'
                    : DateFormat('MMM d, h:mm a').format(nextEvent.eventDate);

                return GestureDetector(
                  onTap: () => context.push('/event/${nextEvent.id}', extra: nextEvent),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [plaza.accent, plaza.accent.withValues(alpha: 0.8)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: plaza.accent.withValues(alpha: 0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.celebration_rounded, color: Colors.white, size: 28),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'UPCOMING CAMPUS EVENT',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.0,
                                  color: Colors.white.withValues(alpha: 0.9),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                nextEvent.title,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                '$dateStr • ${nextEvent.venue}',
                                style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.85)),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 16),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}

  Widget _buildCategoryTile(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required String route,
    required Color color,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return CampusCard(
      onTap: () {
        HapticFeedback.lightImpact();
        context.push(route);
      },
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withAlpha(25),
              borderRadius: BorderRadius.circular(CampusRadius.sm),
            ),
            child: Icon(icon, size: 20, color: color),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: CampusTextStyles.headingMD(
                  color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
                ).copyWith(fontSize: 13),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: CampusTextStyles.bodySM(
                  color: isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary,
                ).copyWith(fontSize: 10),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(
    BuildContext context, {
    required String title,
    required String actionLabel,
    required VoidCallback onTap,
  }) {
    return CampusSectionHeader(
      title: title,
      seeAllLabel: actionLabel,
      onSeeAll: onTap,
      padding: EdgeInsets.zero,
    );
  }

  Widget _buildRichEmptySection({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required String ctaLabel,
    required VoidCallback onTap,
  }) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: plaza.surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: plaza.borderColor),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: plaza.accent.withValues(alpha: isDark ? 0.12 : 0.08),
              border: Border.all(
                color: plaza.accent.withValues(alpha: isDark ? 0.22 : 0.16),
              ),
            ),
            child: Icon(icon, color: plaza.accent, size: 28),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: plaza.textSecondary),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () {
              HapticFeedback.lightImpact();
              onTap();
            },
            icon: const Icon(Icons.add_rounded, size: 16),
            label: Text(ctaLabel, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: plaza.accent,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHousingCard(BuildContext context, HousingListing item) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final imageUrl = item.photos.isNotEmpty ? item.photos.first : '';

    return KeepAliveWrapper(
      child: GestureDetector(
        onTap: () => context.push('/listing/${item.id}', extra: item),
        child: Container(
          width: 184,
          decoration: BoxDecoration(
            color: plaza.surfaceColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: plaza.borderColor.withValues(alpha: isDark ? 0.8 : 0.65),
              width: 0.8,
            ),
            boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PlazaImage(
                      imageUrl: imageUrl.isNotEmpty ? imageUrl : null,
                      width: double.infinity,
                      height: double.infinity,
                      category: PlazaImageCategory.housing,
                      fallbackLabel: item.title,
                    ),
                    if (item.isVerified)
                      Positioned(
                        top: 10,
                        left: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: CampusColors.success,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'Verified',
                            style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, letterSpacing: -0.2),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      PlazaCurrency.compact(item.rentAmount, period: 'yr'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: plaza.accent,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.address ?? 'Near Campus Gate',
                      style: TextStyle(fontSize: 11, color: plaza.textSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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

  Widget _buildVideoTourExploreCard(BuildContext context, HousingListing item) {
    final plaza = context.plaza;
    final poster = item.photos.isNotEmpty ? item.photos.first : null;

    return KeepAliveWrapper(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          VideoTourPlayer.show(
            context,
            item.videoUrl!,
            title: item.title,
            posterUrl: poster,
          );
        },
        child: Container(
          width: 220,
          decoration: BoxDecoration(
            color: plaza.surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: plaza.borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              PlazaImage(
                imageUrl: poster,
                width: double.infinity,
                height: double.infinity,
                category: PlazaImageCategory.housing,
                fallbackLabel: item.title,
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
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.blueAccent.withValues(alpha: 0.9),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 24),
                ),
              ),
              Positioned(
                bottom: 8,
                left: 10,
                right: 10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      item.title,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      PlazaCurrency.compact(item.rentAmount, period: 'yr'),
                      style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.w800, fontSize: 11),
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

  Widget _buildMarketplaceCard(BuildContext context, MarketplaceListing item) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final imageUrl = item.photos.isNotEmpty ? item.photos.first : '';

    return KeepAliveWrapper(
      child: GestureDetector(
        onTap: () => context.push('/marketplace/${item.id}', extra: item),
        child: Container(
          width: 172,
          decoration: BoxDecoration(
            color: plaza.surfaceColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: plaza.borderColor.withValues(alpha: isDark ? 0.8 : 0.65),
              width: 0.8,
            ),
            boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: PlazaImage(
                  imageUrl: imageUrl.isNotEmpty ? imageUrl : null,
                  width: double.infinity,
                  height: double.infinity,
                  category: PlazaImageCategory.marketplace,
                  fallbackLabel: item.title,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, letterSpacing: -0.2),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      PlazaCurrency.compact(item.price),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: plaza.accent,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.locationText?.isNotEmpty == true ? item.locationText! : 'FULAFIA Campus',
                      style: TextStyle(fontSize: 11, color: plaza.textSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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

  Widget _buildFoodExploreCard(BuildContext context, FoodItem item) {
    final plaza = context.plaza;

    return KeepAliveWrapper(
      child: GestureDetector(
        onTap: () => context.push('/food'),
        child: Container(
          width: 150,
          decoration: BoxDecoration(
            color: plaza.surfaceColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: plaza.borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: PlazaImage(
                  imageUrl: item.photoUrl,
                  width: double.infinity,
                  height: double.infinity,
                  category: PlazaImageCategory.food,
                  fallbackLabel: item.name,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      PlazaCurrency.compact(item.price),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: plaza.accent,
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

  Widget _buildAcademicRow(BuildContext context, AcademicMaterial item) {
    final plaza = context.plaza;
    return KeepAliveWrapper(
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: plaza.surfaceColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: plaza.borderColor),
        ),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.blue.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.picture_as_pdf_rounded, color: Colors.blue, size: 20),
          ),
          title: Text(
            item.courseCode,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          subtitle: Text(
            '${item.courseTitle} • ${item.sessionYear}',
            style: TextStyle(fontSize: 11, color: plaza.textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.chevron_right_rounded, size: 20, color: Colors.grey),
          onTap: () {
            HapticFeedback.lightImpact();
            context.push('/material/${item.id}', extra: item);
          },
        ),
      ),
    );
  }
}
