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

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  final List<Map<String, dynamic>> _categories = [
    {'label': 'All', 'id': 'All', 'icon': Icons.grid_view_rounded},
    {'label': 'Tech', 'id': 'electronics', 'icon': Icons.devices_rounded},
    {'label': 'Appliances', 'id': 'appliances', 'icon': Icons.kitchen_rounded},
    {'label': 'Books', 'id': 'books', 'icon': Icons.menu_book_rounded},
    {'label': 'Fashion', 'id': 'fashion', 'icon': Icons.checkroom_rounded},
    {'label': 'Furniture', 'id': 'furniture', 'icon': Icons.chair_rounded},
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final listingsState = ref.watch(marketplaceListingsProvider);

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
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: 14),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.white,
                    borderRadius: BorderRadius.circular(40),
                    border: Border.all(color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.08)),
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
                      Icon(Icons.search_rounded, color: isDark ? Colors.white : Colors.black, size: 22),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: TextField(
                          onChanged: (val) {
                            _debounce?.cancel();
                            _debounce = Timer(const Duration(milliseconds: 300), () {
                              setState(() => _searchQuery = val.trim().toLowerCase());
                            });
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
                          onTap: () => setState(() => _searchQuery = ''),
                          child: Icon(Icons.close_rounded, size: 18, color: isDark ? Colors.white54 : Colors.black54),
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
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                  itemCount: _categories.length,
                  itemBuilder: (context, index) {
                    final cat = _categories[index];
                    final isSelected = _selectedCategory == cat['id'];
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedCategory = cat['id'] as String);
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
                                  ? (isDark ? Colors.white : Colors.black)
                                  : (isDark ? Colors.white38 : Colors.black38),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              cat['label'] as String,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                color: isSelected
                                    ? (isDark ? Colors.white : Colors.black)
                                    : (isDark ? Colors.white38 : Colors.black38),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              height: 2,
                              width: isSelected ? 24 : 0,
                              decoration: BoxDecoration(
                                color: isSelected ? (isDark ? Colors.white : Colors.black) : Colors.transparent,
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
              Divider(height: 1, color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
            ],
          ),
        ),

        // ── Grid Feed ──
        Expanded(
          child: RefreshIndicator(
            color: plaza.accent,
            onRefresh: () async {
              ref.invalidate(marketplaceListingsProvider);
              await ref.read(marketplaceListingsProvider.future);
            },
            child: listingsState.when(
              data: (allListings) {
                final filtered = allListings.where((item) {
                  final matchQuery = _searchQuery.isEmpty ||
                      item.title.toLowerCase().contains(_searchQuery) ||
                      (item.description?.toLowerCase().contains(_searchQuery) ?? false) ||
                      (item.locationText?.toLowerCase().contains(_searchQuery) ?? false);
                  final matchCategory = _selectedCategory == 'All' ||
                      item.category.toLowerCase() == _selectedCategory.toLowerCase();
                  return matchQuery && matchCategory;
                }).toList();

                if (filtered.isEmpty) {
                  return ListView(
                    children: [
                      SizedBox(
                        height: MediaQuery.of(context).size.height * 0.5,
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.shopping_bag_outlined,
                                size: 64,
                                color: plaza.textSecondary,
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                'No marketplace items found.',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: plaza.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                }

                return GridView.builder(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    childAspectRatio: 0.60,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    return _ModernMarketplaceCard(listing: filtered[index]);
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(
                child: Text(
                  'Error loading marketplace: $err',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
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
  ConsumerState<_ModernMarketplaceCard> createState() => _ModernMarketplaceCardState();
}

class _ModernMarketplaceCardState extends ConsumerState<_ModernMarketplaceCard> with SingleTickerProviderStateMixin {
  bool _showHeart = false;
  late AnimationController _heartAnimController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _heartAnimController = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.3), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.3, end: 1.0), weight: 50),
    ]).animate(CurvedAnimation(parent: _heartAnimController, curve: Curves.easeInOut));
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
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);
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
        ref.read(toggleFavoriteControllerProvider.notifier).toggleSimple(listing.id, 'marketplace');
      },
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.06),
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
  imageUrl: CloudinaryUrl.thumbnail(listing.photos.first),
  memCacheWidth: 400, fit: BoxFit.cover,
  placeholder: (context, url) => Container(
    color: Colors.grey.shade200,
    child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
  ),
  errorWidget: (context, url, error) => Container(
    color: Colors.grey.shade300,
    child: const Center(child: Icon(Icons.broken_image_rounded, color: Colors.grey)),
  ),
)
                      : Container(
                          color: isDark ? Colors.grey.shade900 : Colors.grey.shade200,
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
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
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
                            decoration: BoxDecoration(color: conditionColor, shape: BoxShape.circle),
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
                  ),

                  // Favorite Button (top-right)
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
                                  .read(toggleFavoriteControllerProvider.notifier)
                                  .toggle(listing.id, 'marketplace', true);
                            } else {
                              SaveToCollectionSheet.show(context, listing.id, 'marketplace');
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.35),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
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
                          shadows: [Shadow(color: Colors.black38, blurRadius: 12)],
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
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.red.shade700,
                              borderRadius: BorderRadius.circular(8),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.3),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                            child: const Text(
                              'SOLD',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 14,
                                letterSpacing: 1.5,
                              ),
                            ),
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
                  if (listing.locationText != null && listing.locationText!.isNotEmpty) ...[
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
