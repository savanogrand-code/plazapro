import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/campus_colors.dart';
import '../../../core/theme/campus_typography.dart';
import '../../../core/theme/campus_spacing.dart';
import '../../../core/theme/campus_shadows.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../shared/widgets/campus_listing_card.dart';
import '../../../shared/widgets/campus_skeleton.dart';
import '../../../shared/widgets/campus_empty_state.dart';
import '../../../shared/widgets/plaza_image.dart';
import '../../favorites/providers/favorites_provider.dart';
import '../../favorites/widgets/save_to_collection_sheet.dart';
import '../models/marketplace_listing.dart';
import '../providers/marketplace_provider.dart';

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
    {'label': 'Appliances', 'id': 'appliances', 'icon': Icons.kitchen_rounded},
    {'label': 'Textbooks', 'id': 'books', 'icon': Icons.menu_book_rounded},
    {'label': 'Fashion', 'id': 'fashion', 'icon': Icons.checkroom_rounded},
    {'label': 'Furniture', 'id': 'furniture', 'icon': Icons.chair_rounded},
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedCategory = ref.watch(marketplaceSelectedCategoryProvider);
    final searchQuery = ref.watch(marketplaceSearchQueryProvider);
    final paginatedState = ref.watch(paginatedMarketplaceProvider);

    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final surface = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return Column(
      children: [
        // ── Search & Filter Header ──
        Container(
          color: bg,
          child: Column(
            children: [
              // Search Input
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(CampusRadius.xl),
                    border: Border.all(color: border),
                    boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.search_rounded, color: CampusColors.amber, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          onChanged: (val) {
                            _debounce?.cancel();
                            _debounce = Timer(const Duration(milliseconds: 300), () {
                              ref.read(marketplaceSearchQueryProvider.notifier).state = val.trim().toLowerCase();
                            });
                          },
                          style: CampusTextStyles.bodyMD(color: textPrimary),
                          decoration: InputDecoration(
                            hintText: 'Search laptops, textbooks, furniture...',
                            hintStyle: CampusTextStyles.bodyMD(color: textSecondary),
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
                          child: Icon(Icons.close_rounded, size: 18, color: textSecondary),
                        ),
                    ],
                  ),
                ),
              ),

              // Category Tabs (Horizontal Pill Badges)
              SizedBox(
                height: 44,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _categories.length,
                  itemBuilder: (context, index) {
                    final cat = _categories[index];
                    final isSelected = selectedCategory == cat['id'];
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          ref.read(marketplaceSelectedCategoryProvider.notifier).state = cat['id'] as String;
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? CampusColors.amber
                                : (isDark ? CampusColors.surfaceDark : CampusColors.surface),
                            borderRadius: BorderRadius.circular(CampusRadius.full),
                            border: Border.all(
                              color: isSelected ? CampusColors.amber : border,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                cat['icon'] as IconData,
                                size: 16,
                                color: isSelected
                                    ? CampusColors.onAmber
                                    : (isSelected ? textPrimary : textSecondary),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                cat['label'] as String,
                                style: CampusTextStyles.labelMD(
                                  color: isSelected ? CampusColors.onAmber : textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              Divider(height: 1, color: border),
            ],
          ),
        ),

        // ── Grid Feed ──
        Expanded(
          child: RefreshIndicator(
            color: CampusColors.amber,
            onRefresh: () async {
              await ref.read(paginatedMarketplaceProvider.notifier).refresh();
            },
            child: Builder(
              builder: (context) {
                final screenWidth = MediaQuery.of(context).size.width;
                final crossAxisCount = screenWidth > 900 ? 4 : (screenWidth > 600 ? 3 : 2);
                final childAspectRatio = screenWidth > 900 ? 0.76 : (screenWidth > 600 ? 0.72 : 0.67);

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
                    itemBuilder: (context, index) => const CampusListingCardSkeleton(),
                  );
                }

                if (paginatedState.error != null && paginatedState.listings.isEmpty) {
                  return CampusErrorView(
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
                      Padding(
                        padding: const EdgeInsets.only(top: 48),
                        child: CampusEmptyState(
                          title: isFiltered ? 'No listings found' : 'No items listed yet',
                          body: isFiltered
                              ? 'No items matched "$searchQuery" in $selectedCategory. Try resetting filters or post the first listing!'
                              : 'Turn your unused gadgets, textbooks, fans, or appliances into cash on campus.',
                          icon: isFiltered ? Icons.search_off_rounded : Icons.storefront_rounded,
                          ctaLabel: isFiltered ? 'Reset Filters' : 'Post the First Item',
                          onCta: () {
                            HapticFeedback.lightImpact();
                            if (isFiltered) {
                              _searchController.clear();
                              ref.read(marketplaceSearchQueryProvider.notifier).state = '';
                              ref.read(marketplaceSelectedCategoryProvider.notifier).state = 'All';
                            } else {
                              context.push('/create-marketplace-listing');
                            }
                          },
                        ),
                      ),
                    ],
                  );
                }

                return GridView.builder(
                  controller: _scrollController,
                  scrollCacheExtent: const ScrollCacheExtent.pixels(800),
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
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: CampusColors.amber,
                            ),
                          ),
                        ),
                      );
                    }
                    return _MarketplaceCardItem(listing: items[index]);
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

class _MarketplaceCardItem extends ConsumerWidget {
  final MarketplaceListing listing;
  const _MarketplaceCardItem({required this.listing});

  String _formatCondition(String raw) {
    switch (raw.toLowerCase()) {
      case 'new':
        return 'Brand New';
      case 'like_new':
        return 'Like New';
      case 'fair':
        return 'Fair';
      case 'good':
        return 'Good';
      default:
        return raw.replaceAll('_', ' ');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSaved = ref.watch(isFavoriteProvider(listing.id));
    final conditionLabel = _formatCondition(listing.condition);
    final isSold = listing.status == 'sold';

    return CampusListingCard(
      imageUrl: listing.photos.isNotEmpty ? listing.photos.first : '',
      category: PlazaImageCategory.marketplace,
      title: listing.title,
      price: PlazaCurrency.format(listing.price),
      location: listing.locationText ?? 'FULAFIA Environs',
      badge: isSold ? null : conditionLabel,
      isSold: isSold,
      isSaved: isSaved,
      isVerified: listing.isFeatured,
      aspectRatio: 1.25,
      onTap: () => context.push('/marketplace/${listing.id}', extra: listing),
      onSave: () {
        HapticFeedback.lightImpact();
        if (isSaved) {
          ref.read(toggleFavoriteControllerProvider.notifier).toggle(listing.id, 'marketplace', true);
        } else {
          SaveToCollectionSheet.show(context, listing.id, 'marketplace');
        }
      },
    );
  }
}
