import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import '../../core/theme/theme_provider.dart';

import '../housing/providers/housing_provider.dart';
import '../housing/models/housing_listing.dart';
import '../marketplace/providers/marketplace_provider.dart';
import '../marketplace/models/marketplace_listing.dart';
import '../food/providers/food_provider.dart';
import '../food/models/food_model.dart';
import '../../core/services/weather_service.dart';
import '../favorites/providers/favorites_provider.dart';
import 'widgets/campus_announcement_banner.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _selectedFeedIndex = 0; // 0: For You, 1: Hostels, 2: Marketplace, 3: Food

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final profile = ref.watch(userProfileProvider).value;

    final housingAsync = ref.watch(listingsProvider);
    final marketAsync = ref.watch(marketplaceListingsProvider);
    final chefsAsync = ref.watch(chefsFeedProvider);
    final weatherAsync = ref.watch(campusWeatherProvider);

    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    return Scaffold(
      backgroundColor: plaza.bg,
      body: RefreshIndicator(
        color: plaza.accent,
        onRefresh: () async {
          ref.invalidate(listingsProvider);
          ref.invalidate(marketplaceListingsProvider);
          ref.invalidate(chefsFeedProvider);
          await Future.wait([
            ref.read(listingsProvider.future),
            ref.read(marketplaceListingsProvider.future),
          ]);
        },
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // ── 1. Compact App Bar with Map, Notifications, and Theme ──
            SliverAppBar(
              floating: true,
              pinned: true,
              backgroundColor: plaza.bg,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              leadingWidth: 48,
              leading: Padding(
                padding: const EdgeInsets.only(left: 14.0),
                child: Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      'assets/images/app_icon.png',
                      width: 32,
                      height: 32,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
              titleSpacing: 8,
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Good ${DateTime.now().hour < 12 ? 'morning' : DateTime.now().hour < 17 ? 'afternoon' : 'evening'}${profile?.fullName != null ? ', ${(profile!.fullName ?? '').split(' ')[0]}' : ''}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      fontSize: 17,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  weatherAsync.when(
                    data: (w) => Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(w.icon, style: const TextStyle(fontSize: 11)),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            '${w.temperature.toStringAsFixed(0)}°C ${w.condition} · FULAFIA',
                            style: TextStyle(
                              color: plaza.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    loading: () => const SizedBox.shrink(),
                    error: (error, stack) => const SizedBox.shrink(),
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
                  icon: const Icon(Icons.notifications_none_rounded, size: 22),
                  tooltip: 'Notifications',
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    context.push('/notifications');
                  },
                ),
                IconButton(
                  icon: Icon(
                    isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                    size: 20,
                  ),
                  tooltip: 'Toggle Theme',
                  onPressed: () {
                    ref.read(themeModeProvider.notifier).toggle();
                  },
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
            ),

            // ── 2. Search Bar ──
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 6),
                child: InkWell(
                  onTap: () => context.push('/search'),
                  borderRadius: AppSpacing.borderRadiusLg,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 12),
                    decoration: BoxDecoration(
                      color: plaza.surfaceColor,
                      borderRadius: AppSpacing.borderRadiusLg,
                      border: Border.all(color: plaza.borderColor),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.search_rounded, color: plaza.accent, size: 20),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            'Search campus rooms, tech, food, past questions...',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: plaza.textSecondary,
                              fontSize: 13,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: plaza.bg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: plaza.borderColor),
                          ),
                          child: Text(
                            '⌘K',
                            style: TextStyle(
                              color: plaza.textSecondary,
                              fontWeight: FontWeight.bold,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // ── 3. Live Broadcast Announcement ──
            const SliverToBoxAdapter(
              child: CampusAnnouncementBanner(),
            ),

            // ── 4. Compact 2-Row Campus Hub (8 Modules) ──
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 12, AppSpacing.lg, 8),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: _buildHubTile(context, 'Hostels', Icons.apartment_rounded, Colors.blue, () => context.push('/housing'))),
                          Expanded(child: _buildHubTile(context, 'Market', Icons.storefront_rounded, Colors.orange, () => context.push('/marketplace'))),
                          Expanded(child: _buildHubTile(context, 'Food', Icons.restaurant_rounded, Colors.deepOrange, () => context.push('/food'))),
                          Expanded(child: _buildHubTile(context, 'Services', Icons.handyman_rounded, Colors.teal, () => context.push('/services'))),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(child: _buildHubTile(context, 'Roomies', Icons.people_alt_rounded, Colors.green, () => context.push('/roommates'))),
                          Expanded(child: _buildHubTile(context, 'Events', Icons.celebration_rounded, Colors.pink, () => context.push('/events'))),
                          Expanded(child: _buildHubTile(context, 'Academics', Icons.school_rounded, Colors.indigo, () => context.push('/academics'))),
                          Expanded(child: _buildHubTile(context, 'Map', Icons.map_rounded, Colors.blueGrey, () => context.push('/map'))),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ── 5. Segmented Feed Selector ──
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 12, AppSpacing.lg, 12),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFeedChip(0, 'For You', Icons.auto_awesome_rounded),
                      const SizedBox(width: 8),
                      _buildFeedChip(1, 'Hostels', Icons.apartment_rounded),
                      const SizedBox(width: 8),
                      _buildFeedChip(2, 'Marketplace', Icons.shopping_bag_outlined),
                      const SizedBox(width: 8),
                      _buildFeedChip(3, 'Kitchens', Icons.soup_kitchen_rounded),
                    ],
                  ),
                ),
              ),
            ),

            // ── 6. Tabbed Dynamic Feed Body ──
            if (_selectedFeedIndex == 0) ...[
              // ── Tab 0: FOR YOU FEED ──
              _buildSectionHeader('Featured Lodges & Hostels', () => context.push('/housing')),
              SliverToBoxAdapter(
                child: housingAsync.when(
                  loading: () => const SizedBox(height: 200, child: Center(child: CircularProgressIndicator())),
                  error: (e, _) => Center(child: Text('Error loading hostels: $e')),
                  data: (listings) {
                    if (listings.isEmpty) return const SizedBox.shrink();
                    return SizedBox(
                      height: 230,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                        scrollDirection: Axis.horizontal,
                        itemCount: listings.length > 5 ? 5 : listings.length,
                        separatorBuilder: (context, index) => const SizedBox(width: 12),
                        itemBuilder: (context, index) => _FeaturedHousingCard(listing: listings[index]),
                      ),
                    );
                  },
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 20)),
              _buildSectionHeader('Trending Marketplace Items', () => context.push('/marketplace')),
              _buildMarketplaceSliverGrid(marketAsync),
            ] else if (_selectedFeedIndex == 1) ...[
              // ── Tab 1: HOSTELS ONLY ──
              housingAsync.when(
                loading: () => const SliverToBoxAdapter(child: Center(child: CircularProgressIndicator())),
                error: (e, _) => SliverToBoxAdapter(child: Center(child: Text('Error: $e'))),
                data: (listings) {
                  if (listings.isEmpty) {
                    return const SliverToBoxAdapter(child: Center(child: Padding(padding: EdgeInsets.all(40), child: Text('No hostels available.'))));
                  }
                  return SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => _CompactHousingTile(listing: listings[index], currency: currencyFormatter),
                        childCount: listings.length,
                      ),
                    ),
                  );
                },
              ),
            ] else if (_selectedFeedIndex == 2) ...[
              // ── Tab 2: MARKETPLACE ONLY ──
              _buildMarketplaceSliverGrid(marketAsync),
            ] else if (_selectedFeedIndex == 3) ...[
              // ── Tab 3: KITCHENS & FOOD ONLY ──
              chefsAsync.when(
                loading: () => const SliverToBoxAdapter(child: Center(child: CircularProgressIndicator())),
                error: (e, _) => SliverToBoxAdapter(child: Center(child: Text('Error: $e'))),
                data: (chefs) {
                  if (chefs.isEmpty) {
                    return const SliverToBoxAdapter(child: Center(child: Padding(padding: EdgeInsets.all(40), child: Text('No campus kitchens open right now.'))));
                  }
                  return SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => _KitchenCard(chef: chefs[index]),
                        childCount: chefs.length,
                      ),
                    ),
                  );
                },
              ),
            ],

            // Bottom space for floating navigation bar
            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
      ),
    );
  }

  Widget _buildHubTile(BuildContext context, String label, IconData icon, Color color, VoidCallback onTap) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 70,
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            Container(
              height: 44,
              width: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: isDark ? 0.18 : 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeedChip(int index, String label, IconData icon) {
    final isSelected = _selectedFeedIndex == index;
    final plaza = context.plaza;

    return FilterChip(
      selected: isSelected,
      avatar: Icon(icon, size: 16, color: isSelected ? Colors.white : plaza.textSecondary),
      label: Text(label),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
        color: isSelected ? Colors.white : plaza.textSecondary,
      ),
      selectedColor: plaza.accent,
      showCheckmark: false,
      onSelected: (selected) {
        HapticFeedback.selectionClick();
        setState(() => _selectedFeedIndex = index);
      },
    );
  }

  Widget _buildSectionHeader(String title, VoidCallback onSeeAll) {
    final theme = Theme.of(context);
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 8, AppSpacing.lg, 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, fontSize: 15)),
            TextButton(
              onPressed: onSeeAll,
              style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
              child: const Text('See all', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMarketplaceSliverGrid(AsyncValue<List<MarketplaceListing>> marketAsync) {
    return marketAsync.when(
      loading: () => const SliverToBoxAdapter(child: Center(child: CircularProgressIndicator())),
      error: (e, _) => SliverToBoxAdapter(child: Center(child: Text('Error: $e'))),
      data: (items) {
        if (items.isEmpty) {
          return const SliverToBoxAdapter(
            child: Center(child: Padding(padding: EdgeInsets.all(40), child: Text('No marketplace items yet.'))),
          );
        }
        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.70,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) => _MarketplaceMiniCard(listing: items[index]),
              childCount: items.length,
            ),
          ),
        );
      },
    );
  }
}

class _FeaturedHousingCard extends StatelessWidget {
  final HousingListing listing;
  const _FeaturedHousingCard({required this.listing});

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    return InkWell(
      onTap: () => context.push('/listing/${listing.id}', extra: listing),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 220,
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                if (listing.photos.isNotEmpty)
                  Image.network(
                    listing.photos.first,
                    height: 120,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      height: 120,
                      color: Colors.grey.shade300,
                      child: const Icon(Icons.broken_image_rounded, color: Colors.grey),
                    ),
                  )
                else
                  Container(
                    height: 120,
                    width: double.infinity,
                    color: plaza.accent.withValues(alpha: 0.1),
                    child: Icon(Icons.apartment_rounded, color: plaza.accent, size: 36),
                  ),
                if (listing.isVerified)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: Colors.blue, borderRadius: BorderRadius.circular(8)),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_circle, color: Colors.white, size: 10),
                          SizedBox(width: 3),
                          Text('Verified', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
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
                    listing.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    listing.address ?? 'Campus Vicinity',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: plaza.textSecondary, fontSize: 11),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${currencyFormatter.format(listing.rentAmount)} / ${listing.rentPeriod}',
                    style: TextStyle(color: plaza.accent, fontWeight: FontWeight.w900, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactHousingTile extends StatelessWidget {
  final HousingListing listing;
  final NumberFormat currency;
  const _CompactHousingTile({required this.listing, required this.currency});

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: () => context.push('/listing/${listing.id}', extra: listing),
          contentPadding: const EdgeInsets.all(10),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: listing.photos.isNotEmpty
                ? Image.network(
                    listing.photos.first,
                    width: 60,
                    height: 60,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(width: 60, height: 60, color: Colors.grey.shade300),
                  )
                : Container(width: 60, height: 60, color: plaza.accent.withValues(alpha: 0.1), child: Icon(Icons.apartment_rounded, color: plaza.accent)),
          ),
          title: Text(listing.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          subtitle: Text(listing.address ?? 'Campus Area', style: TextStyle(color: plaza.textSecondary, fontSize: 11)),
          trailing: Text(
            currency.format(listing.rentAmount),
            style: TextStyle(color: plaza.accent, fontWeight: FontWeight.w900, fontSize: 13),
          ),
        ),
      ),
    );
  }
}

class _MarketplaceMiniCard extends ConsumerWidget {
  final MarketplaceListing listing;
  const _MarketplaceMiniCard({required this.listing});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    return InkWell(
      onTap: () => context.push('/marketplace/${listing.id}', extra: listing),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                children: [
                  if (listing.photos.isNotEmpty)
                    Image.network(
                      listing.photos.first,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: Colors.grey.shade300,
                        child: const Center(child: Icon(Icons.broken_image_rounded, color: Colors.grey)),
                      ),
                    )
                  else
                    Container(
                      color: plaza.accent.withValues(alpha: 0.08),
                      child: Center(child: Icon(Icons.shopping_bag_outlined, color: plaza.accent)),
                    ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Consumer(
                      builder: (context, ref, _) {
                        final isSaved = ref.watch(isFavoriteProvider(listing.id));
                        return GestureDetector(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            ref.read(toggleFavoriteControllerProvider.notifier).toggleSimple(listing.id, 'marketplace');
                          },
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.5),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              isSaved ? Icons.favorite : Icons.favorite_border,
                              color: isSaved ? Colors.redAccent : Colors.white,
                              size: 14,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    listing.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    currencyFormatter.format(listing.price),
                    style: TextStyle(color: plaza.accent, fontWeight: FontWeight.w900, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KitchenCard extends StatelessWidget {
  final KitchenChef chef;
  const _KitchenCard({required this.chef});

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: () => context.push('/kitchen/${chef.id}', extra: chef),
          contentPadding: const EdgeInsets.all(12),
          leading: CircleAvatar(
            radius: 24,
            backgroundColor: Colors.deepOrange.withValues(alpha: 0.15),
            child: const Icon(Icons.soup_kitchen_rounded, color: Colors.deepOrange, size: 24),
          ),
          title: Text(chef.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          subtitle: Text(
            '${chef.specialty} • ${chef.deliveryTime} delivery',
            style: TextStyle(color: plaza.textSecondary, fontSize: 11),
          ),
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: (chef.isOpenNow ? Colors.green : Colors.grey).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              chef.isOpenNow ? 'OPEN' : 'CLOSED',
              style: TextStyle(
                color: chef.isOpenNow ? Colors.green : Colors.grey,
                fontWeight: FontWeight.bold,
                fontSize: 10,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
