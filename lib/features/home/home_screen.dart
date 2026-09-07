import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/utils/cloudinary_url_helper.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:google_fonts/google_fonts.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/theme/app_colors.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'package:plaza/features/chat/providers/chat_provider.dart';

import '../housing/providers/housing_provider.dart';
import '../housing/models/housing_listing.dart';
import '../marketplace/providers/marketplace_provider.dart';
import '../marketplace/models/marketplace_listing.dart';
import '../food/providers/food_provider.dart';
import '../food/models/food_model.dart';
import '../favorites/providers/favorites_provider.dart';
import 'package:animate_do/animate_do.dart';
import 'widgets/campus_announcement_banner.dart';
import '../../shared/widgets/plaza_error_view.dart';
import '../../shared/widgets/plaza_section_header.dart';
import '../../shared/widgets/plaza_skeleton.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final ScrollController _trendingScrollController = ScrollController();
  Timer? _carouselTimer;

  @override
  void initState() {
    super.initState();
    _startCarouselTimer();
  }

  void _startCarouselTimer() {
    _carouselTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (_trendingScrollController.hasClients && mounted) {
        // Skip auto-scroll tick if user is actively touching or scrolling the list
        if (_trendingScrollController.position.isScrollingNotifier.value) return;

        final double maxScroll =
            _trendingScrollController.position.maxScrollExtent;
        final double currentScroll = _trendingScrollController.offset;
        const double jumpSize = 192.0; // 180 width + 12 spacing

        if (currentScroll + jumpSize >= maxScroll) {
          _trendingScrollController.animateTo(
            0,
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeInOut,
          );
        } else {
          _trendingScrollController.animateTo(
            currentScroll + jumpSize,
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeInOut,
          );
        }
      }
    });
  }

  @override
  void dispose() {
    _carouselTimer?.cancel();
    _trendingScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final profile = ref.watch(userProfileProvider).value;

    final housingAsync = ref.watch(featuredHousingProvider);
    final marketAsync = ref.watch(trendingMarketplaceProvider);
    final chefsAsync = ref.watch(chefsFeedProvider);

    return Scaffold(
      backgroundColor: plaza.bg,
      body: RefreshIndicator(
        color: plaza.accent,
        onRefresh: () async {
          ref.read(featuredHousingProvider.notifier).refresh();
          ref.read(trendingMarketplaceProvider.notifier).refresh();
          ref.invalidate(chefsFeedProvider);
          await ref.read(chefsFeedProvider.future);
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
                    style: GoogleFonts.dmSerifDisplay(
                      fontSize: 24,
                      fontWeight: FontWeight.w400,
                      color: isDark ? Colors.white : const Color(0xFF1E1E1E),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
                GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    context.push('/profile');
                  },
                  child: Container(
                    margin: const EdgeInsets.only(right: AppSpacing.lg),
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: plaza.accent.withValues(alpha: 0.4),
                        width: 1.5,
                      ),
                    ),
                    child: CircleAvatar(
                      radius: 17,
                      backgroundColor: isDark
                          ? Colors.grey.shade800
                          : const Color(0xFFF3E9DF),
                      backgroundImage: (profile?.avatarUrl != null &&
                              profile!.avatarUrl!.isNotEmpty)
                          ? CachedNetworkImageProvider(
                              CloudinaryUrl.thumbnail(profile.avatarUrl!),
                            )
                          : null,
                      child: (profile?.avatarUrl == null ||
                              profile!.avatarUrl!.isEmpty)
                          ? Text(
                              (profile?.fullName != null &&
                                      profile!.fullName!.isNotEmpty)
                                  ? profile.fullName![0].toUpperCase()
                                  : 'P',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: plaza.accent,
                              ),
                            )
                          : null,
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
                      width: 290,
                      child: PlazaSkeletonCard(imageHeight: 145),
                    ),
                  ),
                ),
                error: (e, _) =>
                    Center(child: Text('Error loading hostels: $e')),
                data: (listings) {
                  if (listings.isEmpty) return const SizedBox.shrink();
                  return SizedBox(
                    height: 255,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                      ),
                      scrollDirection: Axis.horizontal,
                      itemCount: listings.length > 5 ? 5 : listings.length,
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

            // ── 6. Campus Kitchens & Dining ──
            _buildSectionHeader(
              'Campus Kitchens & Dining',
              () => context.push('/food'),
            ),
            SliverToBoxAdapter(
              child: chefsAsync.when(
                loading: () => const SizedBox(
                  height: 80,
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => PlazaErrorView(message: e.toString()),
                data: (chefs) {
                  if (chefs.isEmpty) return const SizedBox.shrink();
                  return SizedBox(
                    height: 90,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                      ),
                      scrollDirection: Axis.horizontal,
                      itemCount: chefs.length > 4 ? 4 : chefs.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(width: AppSpacing.md),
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
            _buildSectionHeader(
              'Trending Marketplace Items',
              () => context.push('/marketplace'),
            ),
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
      {
        'label': 'Housing',
        'icon': Icons.home_outlined,
        'route': '/housing',
      },
      {
        'label': 'Market',
        'icon': Icons.storefront_outlined,
        'route': '/marketplace',
      },
      {
        'label': 'Food',
        'icon': Icons.dinner_dining_outlined,
        'route': '/food',
        'comingSoon': true,
      },
      {
        'label': 'Events',
        'icon': Icons.event_outlined,
        'route': '/events',
        'comingSoon': true,
      },
      {
        'label': 'Study',
        'icon': Icons.menu_book_outlined,
        'route': '/academics',
        'comingSoon': true,
      },
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 6,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(modules.length, (index) {
          final m = modules[index];
          final icon = m['icon'] as IconData;
          final label = m['label'] as String;
          final route = m['route'] as String;
          final isComingSoon = m['comingSoon'] as bool? ?? false;

          return _AnimatedHubTile(
            index: index,
            label: label,
            icon: icon,
            color: context.plaza.accent,
            isDark: isDark,
            isComingSoon: isComingSoon,
            onTap: () {
              HapticFeedback.lightImpact();
              if (isComingSoon) {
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
          );
        }),
      ),
    );
  }

  Widget _buildSectionHeader(String title, VoidCallback onSeeAll) {
    return SliverToBoxAdapter(
      child: PlazaSectionHeader(
        title: title,
        actionLabel: 'See all',
        onAction: onSeeAll,
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 8, AppSpacing.lg, 8),
      ),
    );
  }

  Widget _buildMarketplaceSliverGrid(
    AsyncValue<List<MarketplaceListing>> marketAsync,
  ) {
    return SliverToBoxAdapter(
      child: marketAsync.when(
        loading: () => const SizedBox(
          height: 260,
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (e, _) => PlazaErrorView(message: e.toString()),
        data: (items) {
          if (items.isEmpty) {
            return const SizedBox(
              height: 260,
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: Text('No marketplace items yet.'),
                ),
              ),
            );
          }
          return SizedBox(
            height: 260,
            child: ListView.separated(
              controller: _trendingScrollController,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (context, index) =>
                  const SizedBox(width: AppSpacing.md),
              itemBuilder: (context, index) {
                return SizedBox(
                  width: 180,
                  child: _MarketplaceMiniCard(listing: items[index]),
                );
              },
            ),
          );
        },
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
                      ? const Color(0xFF2B231B)
                      : const Color(0xFFF6EFE6),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: widget.isDark
                        ? const Color(0xFF3D3228)
                        : const Color(0xFFECE2D5),
                    width: 1,
                  ),
                ),
                child: Icon(
                  widget.icon,
                  size: 24,
                  color: widget.isDark
                      ? const Color(0xFFD4A574)
                      : const Color(0xFF2C2219),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: widget.isDark
                      ? Colors.white70
                      : const Color(0xFF2C2219),
                ),
              ),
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
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currencyFormatter = NumberFormat.currency(
      symbol: '₦',
      decimalDigits: 0,
    );

    return InkWell(
      onTap: () => context.push('/listing/${listing.id}', extra: listing),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 290,
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDark
                ? Colors.white10
                : Colors.black.withValues(alpha: 0.06),
          ),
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
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                if (listing.photos.isNotEmpty)
                  CachedNetworkImage(
                    imageUrl: CloudinaryUrl.thumbnail(listing.photos.first),
                    memCacheWidth: 500,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    height: 145,
                    placeholder: (context, url) => Pulse(
                      infinite: true,
                      child: Container(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.grey.shade900
                            : Colors.grey.shade200,
                      ),
                    ),
                    errorWidget: (context, url, error) => Container(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.grey.shade900
                          : Colors.grey.shade300,
                      child: const Center(
                        child: Icon(
                          Icons.broken_image_rounded,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                  )
                else
                  Container(
                    height: 145,
                    width: double.infinity,
                    color: plaza.accent.withValues(alpha: 0.1),
                    child: Icon(
                      Icons.apartment_rounded,
                      color: plaza.accent,
                      size: 36,
                    ),
                  ),

                // Top-left: Green Verified Pill Badge
                if (listing.isVerified)
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF107C41),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 13,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Verified',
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

                // Top-right: Heart Favorite
                Positioned(
                  top: 8,
                  right: 8,
                  child: Consumer(
                    builder: (context, ref, _) {
                      final isSaved = ref.watch(isFavoriteProvider(listing.id));
                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          ref
                              .read(toggleFavoriteControllerProvider.notifier)
                              .toggleSimple(listing.id, 'housing');
                        },
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.4),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isSaved ? Icons.favorite : Icons.favorite_border,
                            color: isSaved ? AppColors.error : Colors.white,
                            size: 15,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),

            // Details Footer with direct Chat CTA
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RichText(
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: currencyFormatter.format(listing.rentAmount),
                                style: TextStyle(
                                  color: isDark
                                      ? Colors.white
                                      : const Color(0xFF1A1A1A),
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                ),
                              ),
                              TextSpan(
                                text: ' / ${listing.rentPeriod.toLowerCase().contains("year") ? "year" : listing.rentPeriod}',
                                style: TextStyle(
                                  color: plaza.textSecondary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          listing.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Icon(
                              Icons.location_on_rounded,
                              size: 12,
                              color: plaza.accent,
                            ),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                listing.address ?? 'Campus Gate, Lafia',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: plaza.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Direct Amber Chat CTA Button
                  InkWell(
                    onTap: () async {
                      HapticFeedback.mediumImpact();
                      final photoUrl = listing.photos.isNotEmpty
                          ? listing.photos.first
                          : '';
                      final convId = await ref
                          .read(startChatControllerProvider.notifier)
                          .startChat(
                            listingId: listing.id,
                            listingType: 'housing',
                            ownerId: listing.ownerId,
                            initialMessage:
                                '[INQUIRY:housing|${listing.id}|${listing.title}|₦${listing.rentAmount}/${listing.rentPeriod}|$photoUrl]',
                          );
                      if (convId != null && context.mounted) {
                        context.push(
                          '/chat/$convId',
                          extra: 'Housing Inquiry: ${listing.title}',
                        );
                      }
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: plaza.accent,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: [
                          BoxShadow(
                            color: plaza.accent.withValues(alpha: 0.3),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.chat_bubble_rounded,
                            color: Colors.white,
                            size: 14,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Chat',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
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
}

class _MarketplaceMiniCard extends ConsumerWidget {
  final MarketplaceListing listing;
  const _MarketplaceMiniCard({required this.listing});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currencyFormatter = NumberFormat.currency(
      symbol: '₦',
      decimalDigits: 0,
    );

    return InkWell(
      onTap: () => context.push('/marketplace/${listing.id}', extra: listing),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark
                ? Colors.white10
                : Colors.black.withValues(alpha: 0.06),
          ),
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
                      memCacheWidth: 400,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => Container(
                        color: Colors.grey.shade200,
                        child: const Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                      errorWidget: (context, url, error) => Container(
                        color: Colors.grey.shade300,
                        child: const Center(
                          child: Icon(
                            Icons.broken_image_rounded,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    )
                  else
                    Container(
                      color: plaza.accent.withValues(alpha: 0.08),
                      child: Center(
                        child: Icon(
                          Icons.shopping_bag_outlined,
                          color: plaza.accent,
                        ),
                      ),
                    ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Consumer(
                      builder: (context, ref, _) {
                        final isSaved = ref.watch(
                          isFavoriteProvider(listing.id),
                        );
                        return GestureDetector(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            ref
                                .read(toggleFavoriteControllerProvider.notifier)
                                .toggleSimple(listing.id, 'marketplace');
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
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          listing.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          currencyFormatter.format(listing.price),
                          style: TextStyle(
                            color: plaza.accent,
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () async {
                      HapticFeedback.lightImpact();
                      final photoUrl = listing.photos.isNotEmpty
                          ? listing.photos.first
                          : '';
                      final convId = await ref
                          .read(startChatControllerProvider.notifier)
                          .startChat(
                            listingId: listing.id,
                            listingType: 'marketplace',
                            ownerId: listing.sellerId,
                            initialMessage:
                                '[INQUIRY:marketplace|${listing.id}|${listing.title}|₦${listing.price}|$photoUrl]',
                          );
                      if (convId != null && context.mounted) {
                        context.push(
                          '/chat/$convId',
                          extra: 'Market Inquiry: ${listing.title}',
                        );
                      }
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isDark
                              ? Colors.white24
                              : Colors.black.withValues(alpha: 0.15),
                          width: 1,
                        ),
                      ),
                      child: Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 13,
                        color: plaza.textSecondary,
                      ),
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
          side: BorderSide(
            color: isDark
                ? Colors.white10
                : Colors.black.withValues(alpha: 0.06),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: () => context.push('/kitchen/${chef.id}', extra: chef),
          contentPadding: const EdgeInsets.all(AppSpacing.md),
          leading: CircleAvatar(
            radius: 24,
            backgroundColor: Colors.deepOrange.withValues(alpha: 0.15),
            child: const Icon(
              Icons.soup_kitchen_rounded,
              color: Colors.deepOrange,
              size: 24,
            ),
          ),
          title: Text(
            chef.name,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          subtitle: Text(
            '${chef.specialty} • ${chef.deliveryTime} delivery',
            style: TextStyle(color: plaza.textSecondary, fontSize: 11),
          ),
          trailing: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: (chef.isOpenNow ? AppColors.success : Colors.grey)
                  .withValues(alpha: 0.15),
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
