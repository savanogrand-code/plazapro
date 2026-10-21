import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/core/utils/cloudinary_url_helper.dart';
import 'package:plaza/shared/widgets/campus_switcher_sheet.dart';
import '../../../features/housing/providers/housing_provider.dart';
import '../../../features/housing/models/housing_listing.dart';
import '../../../features/marketplace/providers/marketplace_provider.dart';
import '../../../features/marketplace/models/marketplace_listing.dart';
import '../../../features/academics/providers/academic_provider.dart';
import '../../../features/academics/models/academic_material.dart';
import '../../../features/events/providers/event_provider.dart';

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
      body: SingleChildScrollView(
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
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 0.95,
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
                  title: 'Campus Map',
                  subtitle: 'Gate & Spots',
                  icon: Icons.map_outlined,
                  route: '/map',
                  color: const Color(0xFF00838F),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // 3. Verified Hostels Near Campus Gate
            _buildSectionHeader(
              context,
              title: 'Hostels Near ${activeCampus.shortName} Gate',
              actionLabel: 'See All Lodges',
              onTap: () => context.push('/housing'),
            ),
            const SizedBox(height: 12),
            housingListingsAsync.when(
              loading: () => const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
              error: (err, stack) => const SizedBox.shrink(),
              data: (listings) {
                final campusListings = listings
                    .where((l) => l.campusId == activeCampus.id || l.campusId.isEmpty)
                    .toList();
                if (campusListings.isEmpty) {
                  return _buildEmptySection('No hostels listed for ${activeCampus.shortName} yet.');
                }
                return SizedBox(
                  height: 220,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: campusListings.take(6).length,
                    separatorBuilder: (context, index) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final item = campusListings[index];
                      return _buildHousingCard(context, item);
                    },
                  ),
                );
              },
            ),
            const SizedBox(height: 24),

            // 4. Trending Student Marketplace Deals
            _buildSectionHeader(
              context,
              title: 'Trending on Campus Marketplace',
              actionLabel: 'Browse All Items',
              onTap: () => context.push('/marketplace'),
            ),
            const SizedBox(height: 12),
            marketplaceListingsAsync.when(
              loading: () => const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
              error: (err, stack) => const SizedBox.shrink(),
              data: (products) {
                final campusProducts = products
                    .where((p) => p.campusId == activeCampus.id || p.campusId.isEmpty)
                    .toList();
                if (campusProducts.isEmpty) {
                  return _buildEmptySection('No marketplace items posted for ${activeCampus.shortName} yet.');
                }
                return SizedBox(
                  height: 200,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: campusProducts.take(6).length,
                    separatorBuilder: (context, index) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final prod = campusProducts[index];
                      return _buildMarketplaceCard(context, prod);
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
              loading: () => const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
              error: (err, stack) => const SizedBox.shrink(),
              data: (materials) {
                if (materials.isEmpty) {
                  return _buildEmptySection('No study materials uploaded for ${activeCampus.shortName} yet.');
                }
                return Column(
                  children: materials.take(4).map((mat) => _buildAcademicRow(context, mat)).toList(),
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
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        context.push(route);
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: plaza.surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: plaza.borderColor),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 20, color: color),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 10, color: plaza.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(
    BuildContext context, {
    required String title,
    required String actionLabel,
    required VoidCallback onTap,
  }) {
    final plaza = context.plaza;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        TextButton(
          onPressed: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                actionLabel,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: plaza.accent,
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 16, color: plaza.accent),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEmptySection(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        child: Text(message, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ),
    );
  }

  Widget _buildHousingCard(BuildContext context, HousingListing item) {
    final plaza = context.plaza;
    final imageUrl = item.photos.isNotEmpty ? item.photos.first : '';

    return GestureDetector(
      onTap: () => context.push('/listing/${item.id}', extra: item),
      child: Container(
        width: 170,
        decoration: BoxDecoration(
          color: plaza.surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: plaza.borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  imageUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: CloudinaryUrl.thumbnail(imageUrl),
                          fit: BoxFit.cover,
                        )
                      : Container(color: Colors.grey.shade300, child: const Icon(Icons.home, color: Colors.grey)),
                  if (item.isVerified)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.green,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text('VERIFIED', style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold)),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '₦${NumberFormat.compact().format(item.rentAmount)}/yr',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: plaza.accent,
                    ),
                  ),
                  Text(
                    item.address ?? 'Near Campus Gate',
                    style: TextStyle(fontSize: 10, color: plaza.textSecondary),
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
  }

  Widget _buildMarketplaceCard(BuildContext context, MarketplaceListing item) {
    final plaza = context.plaza;
    final imageUrl = item.photos.isNotEmpty ? item.photos.first : '';

    return GestureDetector(
      onTap: () => context.push('/marketplace/${item.id}', extra: item),
      child: Container(
        width: 140,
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
              child: imageUrl.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: CloudinaryUrl.thumbnail(imageUrl),
                      fit: BoxFit.cover,
                      width: double.infinity,
                    )
                  : Container(color: Colors.grey.shade200, child: const Icon(Icons.shopping_bag, color: Colors.grey)),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '₦${NumberFormat.compact().format(item.price)}',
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
    );
  }

  Widget _buildAcademicRow(BuildContext context, AcademicMaterial item) {
    final plaza = context.plaza;
    return Container(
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
    );
  }
}
