import 'dart:async';
import 'package:flutter/material.dart';
import '../../../shared/widgets/plaza_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/theme/app_colors.dart';
import 'package:plaza/features/favorites/providers/favorites_provider.dart';
import '../../../core/utils/currency_helper.dart';
import 'package:plaza/shared/widgets/plaza_empty_state.dart';
import 'package:plaza/shared/widgets/plaza_error_view.dart';
import 'package:plaza/shared/widgets/plaza_skeleton.dart';
import 'package:plaza/shared/widgets/plaza_badge.dart';
import 'package:plaza/features/favorites/widgets/save_to_collection_sheet.dart';
import '../providers/marketplace_provider.dart';
import '../models/marketplace_listing.dart';

class MarketplaceFeed extends ConsumerStatefulWidget {
  const MarketplaceFeed({super.key});

  @override
  ConsumerState<MarketplaceFeed> createState() => _MarketplaceFeedState();
}

class _MarketplaceFeedState extends ConsumerState<MarketplaceFeed> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _searchController.text = ref.read(marketplaceSearchQueryProvider);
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
    _searchController.dispose();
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

    final selectedCategory = ref.watch(marketplaceSelectedCategoryProvider);
    final searchQuery = ref.watch(marketplaceSearchQueryProvider);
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
                          controller: _searchController,
                          onChanged: (val) {
                            _debounce?.cancel();
                            _debounce = Timer(
                              const Duration(milliseconds: 300),
                              () {
                                ref.read(marketplaceSearchQueryProvider.notifier).state = val.trim().toLowerCase();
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
                      if (searchQuery.isNotEmpty)
                        GestureDetector(
                          onTap: () {
                            _searchController.clear();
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
                    final isSelected = selectedCategory == cat['id'];
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref.read(marketplaceSelectedCategoryProvider.notifier).state = cat['id'] as String;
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
            child: Builder(
              builder: (context) {
                final screenWidth = MediaQuery.of(context).size.width;
                final crossAxisCount = screenWidth > 900 ? 4 : (screenWidth > 600 ? 3 : 2);
                final childAspectRatio = screenWidth > 900 ? 0.72 : (screenWidth > 600 ? 0.68 : 0.60);

                if (paginatedState.isLoadingInitial) {
                  return GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                      childAspectRatio: childAspectRatio,
                    ),
                    itemCount: 6,
                    itemBuilder: (context, index) => const PlazaSkeletonCard(imageHeight: 140),
                  );
                }

                if (paginatedState.error != null && paginatedState.listings.isEmpty) {
                  return PlazaErrorView(
                    message: paginatedState.error!,
                    onRetry: () => ref.read(paginatedMarketplaceProvider.notifier).refresh(),
                  );
                }

                final items = paginatedState.listings;
                if (items.isEmpty) {
                  final isFiltered = searchQuery.isNotEmpty || selectedCategory != 'All';
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(
                        height: MediaQuery.of(context).size.height * 0.55,
                        child: PlazaEmptyState(
                          title: isFiltered ? 'No listings found' : 'No items listed yet',
                          subtitle: isFiltered
                              ? 'No items matched "$searchQuery" in $selectedCategory. Try searching for something else or be the first to sell!'
                              : 'Turn your unused gadgets, textbooks, fans, or appliances into cash on campus.',
                          icon: isFiltered ? Icons.search_off_rounded : Icons.storefront_rounded,
                          actionLabel: isFiltered ? 'Reset Filters' : 'Post the First Item',
                          actionIcon: isFiltered ? Icons.refresh_rounded : Icons.add_rounded,
                          onAction: () {
                            HapticFeedback.lightImpact();
                            if (isFiltered) {
                              _searchController.clear();
                              ref.read(marketplaceSearchQueryProvider.notifier).state = '';
                              ref.read(marketplaceSelectedCategoryProvider.notifier).state = 'All';
                            } else {
                              context.push('/create-marketplace-listing');
                            }
                          },
                          secondaryActionLabel: isFiltered ? 'Sell an Item Instead' : null,
                          onSecondaryAction: isFiltered
                              ? () {
                                  HapticFeedback.lightImpact();
                                  context.push('/create-marketplace-listing');
                                }
                              : null,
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
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    childAspectRatio: childAspectRatio,
                  ),
                  itemCount: items.length + (paginatedState.isLoadingMore ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == items.length) {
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
                    return _ModernMarketplaceCard(listing: items[index]);
                  },
                );
              },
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
          borderRadius: BorderRadius.circular(20),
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
                  PlazaImage(
                    imageUrl: listing.photos.isNotEmpty ? listing.photos.first : null,
                    width: double.infinity,
                    height: double.infinity,
                    category: PlazaImageCategory.marketplace,
                    fallbackLabel: listing.title,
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
                    PlazaCurrency.format(listing.price),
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
