import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/utils/cloudinary_url_helper.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/theme/app_colors.dart';
import 'package:plaza/features/favorites/providers/favorites_provider.dart';
import 'package:plaza/shared/widgets/plaza_empty_state.dart';
import 'package:plaza/shared/widgets/plaza_error_view.dart';
import 'package:plaza/shared/widgets/plaza_badge.dart';
import 'package:animate_do/animate_do.dart';
import 'package:plaza/features/favorites/widgets/save_to_collection_sheet.dart';
import '../providers/marketplace_provider.dart';
import '../models/marketplace_listing.dart';

class MarketplaceFeed extends ConsumerStatefulWidget {
  const MarketplaceFeed({super.key});

  @override
  ConsumerState<MarketplaceFeed> createState() => _MarketplaceFeedState();
}

class _MarketplaceFeedState extends ConsumerState<MarketplaceFeed> {
  String _searchQuery = '';
  String _selectedCategory = 'All';
  Timer? _debounce;
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 300) {
      ref.read(paginatedMarketplaceProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  final List<Map<String, dynamic>> _categories = [
    {'label': 'All', 'id': 'All', 'icon': Icons.grid_view_rounded},
    {'label': 'Electronics', 'id': 'electronics', 'icon': Icons.devices_rounded},
    {'label': 'Home Appliances', 'id': 'appliances', 'icon': Icons.kitchen_rounded},
    {'label': 'Textbooks', 'id': 'books', 'icon': Icons.menu_book_rounded},
    {'label': 'Fashion', 'id': 'fashion', 'icon': Icons.checkroom_rounded},
    {'label': 'Furniture', 'id': 'furniture', 'icon': Icons.chair_rounded},
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final listingsState = ref.watch(
      marketplaceListingsProvider((
        query: _searchQuery,
        category: _selectedCategory,
      )),
    );
    // Paginated state for infinite scroll
    final paginatedState = ref.watch(paginatedMarketplaceProvider);

    return Column(
      children: [
        // ── Search & Filter Header ──
        Container(
          color: plaza.bg,
          child: Column(
            children: [
              // Search Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xl,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: isDark
                          ? Colors.white12
                          : Colors.black.withValues(alpha: 0.08),
                    ),
                    boxShadow: isDark
                        ? []
                        : [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                          ],
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.search_rounded, color: plaza.accent, size: 22),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: TextField(
                          onChanged: (val) {
                            _debounce?.cancel();
                            _debounce = Timer(
                              const Duration(milliseconds: 300),
                              () {
                                setState(
                                  () => _searchQuery = val.trim().toLowerCase(),
                                );
                                ref.read(marketplaceSearchQueryProvider.notifier).state = _searchQuery;
                              },
                            );
                          },
                          style: const TextStyle(fontSize: 16),
                          decoration: InputDecoration(
                            hintText: 'Search laptops, textbooks, furniture...',
                            hintStyle: TextStyle(
                              color: isDark ? Colors.white38 : Colors.black38,
                              fontWeight: FontWeight.w600,
                            ),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      if (_searchQuery.isNotEmpty)
                        GestureDetector(
                          onTap: () {
                            setState(() => _searchQuery = '');
                            ref.read(marketplaceSearchQueryProvider.notifier).state = '';
                          },
                          child: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: isDark ? Colors.white54 : Colors.black54,
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // Category Tabs
              SizedBox(
                height: 64,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xl,
                  ),
                  itemCount: _categories.length,
                  itemBuilder: (context, index) {
                    final cat = _categories[index];
                    final isSelected = _selectedCategory == cat['id'];
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedCategory = cat['id'] as String);
                        ref.read(marketplaceSelectedCategoryProvider.notifier).state = _selectedCategory;
                      },
                      child: Container(
                        margin: const EdgeInsets.only(right: AppSpacing.xxl),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              cat['icon'] as IconData,
                              size: 22,
                              color: isSelected
                                  ? plaza.accent
                                  : plaza.textSecondary,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              cat['label'] as String,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: isSelected
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: isSelected
                                    ? plaza.accent
                                    : plaza.textSecondary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              height: 2,
                              width: isSelected ? 24 : 0,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? plaza.accent
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(1),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Divider(
                height: 1,
                color: isDark
                    ? Colors.white10
                    : Colors.black.withValues(alpha: 0.06),
              ),
            ],
          ),
        ),

        // ── Grid Feed ──
        Expanded(
          child: RefreshIndicator(
            color: plaza.accent,
            onRefresh: () async {
              await ref.read(paginatedMarketplaceProvider.notifier).refresh();
            },
            child: listingsState.when(
              data: (filtered) {
                if (filtered.isEmpty) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(
                        height: MediaQuery.of(context).size.height * 0.6,
                        child: const PlazaEmptyState(
                          title: 'No listings found',
                          subtitle: 'Try adjusting your filters',
                          icon: Icons.search_off_rounded,
                        ),
                      ),
                    ],
                  );
                }

                return GridView.builder(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: EdgeInsets.fromLTRB(16, 16, 16, paginatedState.isLoadingMore ? 16 : 100),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    childAspectRatio: 0.60,
                  ),
                  itemCount: filtered.length + (paginatedState.isLoadingMore ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == filtered.length) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      );
                    }
                    return _ModernMarketplaceCard(listing: filtered[index]);
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => PlazaErrorView(message: err.toString()),
            ),
          ),
        ),
      ],
    );
  }
}

class _ModernMarketplaceCard extends ConsumerStatefulWidget {
  final MarketplaceListing listing;

  const _ModernMarketplaceCard({required this.listing});

  @override
  ConsumerState<_ModernMarketplaceCard> createState() =>
      _ModernMarketplaceCardState();
}

class _ModernMarketplaceCardState extends ConsumerState<_ModernMarketplaceCard>
    with SingleTickerProviderStateMixin {
  bool _showHeart = false;
  late AnimationController _heartAnimController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _heartAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _scaleAnimation =
        TweenSequence<double>([
          TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.3), weight: 50),
          TweenSequenceItem(tween: Tween(begin: 1.3, end: 1.0), weight: 50),
        ]).animate(
          CurvedAnimation(
            parent: _heartAnimController,
            curve: Curves.easeInOut,
          ),
        );
  }

  @override
  void dispose() {
    _heartAnimController.dispose();
    super.dispose();
  }

  void _triggerHeart() {
    HapticFeedback.mediumImpact();
    setState(() => _showHeart = true);
    _heartAnimController.forward().then((_) {
      Future.delayed(const Duration(milliseconds: 400), () {
        if (mounted) {
          _heartAnimController.reverse().then((_) {
            if (mounted) setState(() => _showHeart = false);
          });
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final currencyFormatter = NumberFormat.currency(
      symbol: '₦',
      decimalDigits: 0,
    );
    final listing = widget.listing;

    Color conditionColor;
    String conditionLabel;
    switch (listing.condition.toLowerCase()) {
      case 'new':
        conditionColor = AppColors.success;
        conditionLabel = 'Brand New';
        break;
      case 'like_new':
        conditionColor = AppColors.info;
        conditionLabel = 'Like New';
        break;
      case 'fair':
        conditionColor = Colors.amber.shade700;
        conditionLabel = 'Fair';
        break;
      default:
        conditionColor = Colors.grey;
        conditionLabel = listing.condition.replaceAll('_', ' ').toUpperCase();
    }

    return GestureDetector(
      onTap: () => context.push('/marketplace/${listing.id}', extra: listing),
      onDoubleTap: () {
        _triggerHeart();
        ref
            .read(toggleFavoriteControllerProvider.notifier)
            .toggleSimple(listing.id, 'marketplace');
      },
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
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
            // ── Photo with floating badge & favorite button ──
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  listing.photos.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: CloudinaryUrl.thumbnail(
                            listing.photos.first,
                          ),
                          memCacheWidth: 400,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Pulse(
                            infinite: true,
                            child: Container(
                              color:
                                  Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? Colors.grey.shade900
                                  : Colors.grey.shade200,
                            ),
                          ),
                          errorWidget: (context, url, error) => Container(
                            color:
                                Theme.of(context).brightness == Brightness.dark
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
                      : Container(
                          color: isDark
                              ? Colors.grey.shade900
                              : Colors.grey.shade200,
                          child: Icon(
                            Icons.shopping_bag_rounded,
                            size: 40,
                            color: Colors.grey.shade500,
                          ),
                        ),

                  // Condition tag (top-left)
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: conditionColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            conditionLabel,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ), // Favorite Button (top-right)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Consumer(
                      builder: (context, ref, child) {
                        final isFav = ref.watch(isFavoriteProvider(listing.id));
                        return GestureDetector(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            if (isFav) {
                              ref
                                  .read(
                                    toggleFavoriteControllerProvider.notifier,
                                  )
                                  .toggle(listing.id, 'marketplace', true);
                            } else {
                              SaveToCollectionSheet.show(
                                context,
                                listing.id,
                                'marketplace',
                              );
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.35),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              isFav
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              color: isFav ? AppColors.error : Colors.white,
                              size: 16,
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  // Double-tap heart animation
                  if (_showHeart)
                    Center(
                      child: ScaleTransition(
                        scale: _scaleAnimation,
                        child: Icon(
                          Icons.favorite_rounded,
                          color: AppColors.error,
                          size: 56,
                          shadows: [
                            Shadow(color: Colors.black38, blurRadius: 12),
                          ],
                        ),
                      ),
                    ),

                  // SOLD Overlay Banner
                  if (listing.status == 'sold')
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.60),
                        ),
                        child: Center(
                          child: PlazaBadge(
                            label: 'SOLD',
                            style: PlazaBadgeStyle.error,
                            onSurface: true,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // ── Info Section ──
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title
                  Text(
                    listing.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),

                  // Price
                  Text(
                    currencyFormatter.format(listing.price),
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),

                  // Location / Campus info
                  if (listing.locationText != null &&
                      listing.locationText!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      listing.locationText!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark ? Colors.white54 : Colors.black54,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
