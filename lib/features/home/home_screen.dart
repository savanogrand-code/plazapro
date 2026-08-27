import 'package:flutter/material.dart';
import '../../core/utils/cloudinary_url_helper.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/theme/app_colors.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import '../../core/services/weather_service.dart';

import '../housing/providers/housing_provider.dart';
import '../housing/models/housing_listing.dart';
import '../marketplace/providers/marketplace_provider.dart';
import '../marketplace/models/marketplace_listing.dart';
import '../food/providers/food_provider.dart';
import '../food/models/food_model.dart';
import '../favorites/providers/favorites_provider.dart';
import 'package:plaza/features/notifications/providers/notifications_provider.dart';
import 'package:animate_do/animate_do.dart';
import 'widgets/campus_announcement_banner.dart';
import '../../shared/widgets/plaza_error_view.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final profile = ref.watch(userProfileProvider).value;

    final housingAsync = ref.watch(listingsProvider);
    final marketAsync = ref.watch(marketplaceListingsProvider((query: '', category: 'All')));
    final chefsAsync = ref.watch(chefsFeedProvider);
    final weatherAsync = ref.watch(campusWeatherProvider);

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
            ref.read(marketplaceListingsProvider((query: '', category: 'All')).future),
            ref.read(chefsFeedProvider.future),
          ]);
        },
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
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
                    'Good ${DateTime.now().hour < 12 ? 'morning' : DateTime.now().hour < 17 ? 'afternoon' : 'evening'}${profile?.fullName != null ? ', ${(profile!.fullName ?? '').split(' ')[0]}' : ''}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  weatherAsync.when(
                    data: (w) => Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(w.icon, style: const TextStyle(fontSize: 11)),
                        const SizedBox(width: AppSpacing.xs),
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
                Consumer(
                  builder: (context, ref, child) {
                    final unreadCount = ref.watch(unreadNotificationsCountProvider);
                    return Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.notifications_none_rounded, size: 22),
                          tooltip: 'Notifications',
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            context.push('/notifications');
                          },
                        ),
                        if (unreadCount > 0)
                          Positioned(
                            top: 8,
                            right: 8,
                            child: Container(
                              padding: const EdgeInsets.all(AppSpacing.xs),
                              decoration: const BoxDecoration(
                                color: AppColors.error,
                                shape: BoxShape.circle,
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 8,
                                minHeight: 8,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
            ),

            // ── 2. Breathable Search Bar ──
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 6),
                child: InkWell(
                  onTap: () => context.push('/search'),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                    decoration: BoxDecoration(
                      color: plaza.surfaceColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: plaza.borderColor),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
                          blurRadius: 10,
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
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Icon(Icons.tune_rounded, size: 18, color: plaza.textSecondary),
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

            // ── 4. 1-Row Compact Campus Hub (8 Modules) ──
            SliverToBoxAdapter(
              child: _buildCampusHubBar(context, isDark),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.sm)),

            // ── 5. Featured Lodges & Hostels ──
            _buildSectionHeader('Featured Lodges & Hostels', () => context.push('/housing')),
            SliverToBoxAdapter(
              child: housingAsync.when(
                loading: () => const SizedBox(height: 180, child: Center(child: CircularProgressIndicator())),
                error: (e, _) => Center(child: Text('Error loading hostels: $e')),
                data: (listings) {
                  if (listings.isEmpty) return const SizedBox.shrink();
                  return SizedBox(
                    height: 220,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                      scrollDirection: Axis.horizontal,
                      itemCount: listings.length > 5 ? 5 : listings.length,
                      separatorBuilder: (context, index) => const SizedBox(width: AppSpacing.md),
                      itemBuilder: (context, index) => _FeaturedHousingCard(listing: listings[index]),
                    ),
                  );
                },
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 14)),

            // ── 6. Campus Kitchens & Dining ──
            _buildSectionHeader('Campus Kitchens & Dining', () => context.push('/food')),
            SliverToBoxAdapter(
              child: chefsAsync.when(
                loading: () => const SizedBox(height: 80, child: Center(child: CircularProgressIndicator())),
                error: (e, _) => PlazaErrorView(message: e.toString()),
                data: (chefs) {
                  if (chefs.isEmpty) return const SizedBox.shrink();
                  return SizedBox(
                    height: 90,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                      scrollDirection: Axis.horizontal,
                      itemCount: chefs.length > 4 ? 4 : chefs.length,
                      separatorBuilder: (context, index) => const SizedBox(width: AppSpacing.md),
                      itemBuilder: (context, index) => SizedBox(
                        width: 250,
                        child: _KitchenCard(chef: chefs[index]),
                      ),
                    ),
                  );
                },
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 14)),

            // ── 7. Trending Marketplace Deals ──
            _buildSectionHeader('Trending Marketplace Items', () => context.push('/marketplace')),
            _buildMarketplaceSliverGrid(marketAsync),

            // Bottom space for floating navigation bar
            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
      ),
    );
  }

  Widget _buildCampusHubBar(BuildContext context, bool isDark) {
    final modules = [
      {'label': 'Hostels', 'icon': Icons.apartment_rounded, 'color': AppColors.info, 'route': '/housing'},
      {'label': 'Market', 'icon': Icons.storefront_rounded, 'color': AppColors.warning, 'route': '/marketplace'},
      {'label': 'Food', 'icon': Icons.restaurant_rounded, 'color': Colors.deepOrange, 'route': '/food'},
      {'label': 'Services', 'icon': Icons.handyman_rounded, 'color': Colors.teal, 'route': '/services'},
      {'label': 'Roomies', 'icon': Icons.people_alt_rounded, 'color': AppColors.success, 'route': '/roommates'},
      {'label': 'Events', 'icon': Icons.celebration_rounded, 'color': Colors.pink, 'route': '/events'},
      {'label': 'Academics', 'icon': Icons.school_rounded, 'color': Colors.indigo, 'route': '/academics'},
      {'label': 'Map', 'icon': Icons.map_rounded, 'color': Colors.blueGrey, 'route': '/map'},
    ];

    return SizedBox(
      height: 80,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
        scrollDirection: Axis.horizontal,
        itemCount: modules.length,
        separatorBuilder: (context, index) => const SizedBox(width: AppSpacing.md),
        itemBuilder: (context, index) {
          final m = modules[index];
          final color = m['color'] as Color;
          final icon = m['icon'] as IconData;
          final label = m['label'] as String;
          final route = m['route'] as String;

          return _AnimatedHubTile(
            index: index,
            label: label,
            icon: icon,
            color: color,
            isDark: isDark,
            onTap: () {
              HapticFeedback.lightImpact();
              context.push(route);
            },
          );
        },
      ),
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
      error: (e, _) => SliverToBoxAdapter(child: PlazaErrorView(message: e.toString())),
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

class _AnimatedHubTile extends StatefulWidget {
  final int index;
  final String label;
  final IconData icon;
  final Color color;
  final bool isDark;
  final VoidCallback onTap;

  const _AnimatedHubTile({
    required this.index,
    required this.label,
    required this.icon,
    required this.color,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<_AnimatedHubTile> createState() => _AnimatedHubTileState();
}

class _AnimatedHubTileState extends State<_AnimatedHubTile> with SingleTickerProviderStateMixin {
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
          child: SizedBox(
            width: 58,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: widget.color.withValues(alpha: widget.isDark ? 0.18 : 0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: widget.color.withValues(alpha: widget.isDark ? 0.35 : 0.25),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: widget.color.withValues(alpha: widget.isDark ? 0.22 : 0.12),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(widget.icon, color: widget.color, size: 22),
                ),
                const SizedBox(height: 5),
                Text(
                  widget.label,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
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
                  CachedNetworkImage(
  imageUrl: CloudinaryUrl.thumbnail(listing.photos.first),
  memCacheWidth: 400, width: double.infinity, fit: BoxFit.cover, height: 120,
  placeholder: (context, url) => Pulse(
    infinite: true,
    child: Container(color: Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade900 : Colors.grey.shade200),
  ),
  errorWidget: (context, url, error) => Container(
    color: Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade900 : Colors.grey.shade300,
    child: const Center(child: Icon(Icons.broken_image_rounded, color: Colors.grey)),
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
                      decoration: BoxDecoration(color: AppColors.info, borderRadius: BorderRadius.circular(8)),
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
                    CachedNetworkImage(
  imageUrl: CloudinaryUrl.thumbnail(listing.photos.first),
  memCacheWidth: 400, width: double.infinity, height: double.infinity, fit: BoxFit.cover,
  placeholder: (context, url) => Container(
    color: Colors.grey.shade200,
    child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
  ),
  errorWidget: (context, url, error) => Container(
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
                            padding: const EdgeInsets.all(AppSpacing.xs),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.5),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              isSaved ? Icons.favorite : Icons.favorite_border,
                              color: isSaved ? AppColors.error : Colors.white,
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
              padding: const EdgeInsets.all(AppSpacing.sm),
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
          contentPadding: const EdgeInsets.all(AppSpacing.md),
          leading: CircleAvatar(
            radius: 24,
            backgroundColor: Colors.deepOrange.withValues(alpha: 0.15),
            child: const Icon(Icons.soup_kitchen_rounded, color: Colors.deepOrange, size: 24),
          ),
          title: Text(chef.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          subtitle: Text('${chef.specialty} • ${chef.deliveryTime} delivery', style: TextStyle(color: plaza.textSecondary, fontSize: 11)),
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
            decoration: BoxDecoration(
              color: (chef.isOpenNow ? AppColors.success : Colors.grey).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              chef.isOpenNow ? 'OPEN' : 'CLOSED',
              style: TextStyle(
                color: chef.isOpenNow ? AppColors.success : Colors.grey,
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
