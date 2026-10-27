import 'dart:async';
import 'package:flutter/material.dart';
import '../../shared/widgets/plaza_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/theme/app_colors.dart';
import 'package:plaza/core/utils/location_service.dart';
import '../../core/utils/currency_helper.dart';
import '../../core/providers/campus_provider.dart';
import 'package:plaza/features/favorites/providers/favorites_provider.dart';
import 'package:plaza/shared/widgets/plaza_empty_state.dart';
import 'package:plaza/shared/widgets/plaza_skeleton.dart';
import 'package:plaza/shared/widgets/plaza_error_view.dart';
import 'package:plaza/shared/widgets/plaza_badge.dart';
import 'package:plaza/features/favorites/widgets/save_to_collection_sheet.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'providers/housing_provider.dart';
import 'models/housing_listing.dart';
import 'package:plaza/features/chat/providers/chat_provider.dart';

class HousingScreen extends ConsumerStatefulWidget {
  final String? initialCategory;
  const HousingScreen({super.key, this.initialCategory});

  @override
  ConsumerState<HousingScreen> createState() => _HousingScreenState();
}

class _HousingScreenState extends ConsumerState<HousingScreen> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    if (widget.initialCategory != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final filters = ref.read(housingFiltersProvider);
        ref.read(housingFiltersProvider.notifier).state = filters.copyWith(
          category: widget.initialCategory,
        );
      });
    }
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 300) {
      ref.read(paginatedHousingProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _openFiltersSheet(BuildContext context) {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const _HousingFiltersBottomSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final listingsState = ref.watch(filteredListingsProvider);
    final filters = ref.watch(housingFiltersProvider);
    final filtersNotifier = ref.read(housingFiltersProvider.notifier);
    final profile = ref.watch(userProfileProvider).value;
    final canListPlace = profile?.role == 'landlord' || profile?.role == 'both';

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: context.canPop()
            ? IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                onPressed: () => context.pop(),
              )
            : null,
        title: Text(
          'Housing',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w900,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              HapticFeedback.lightImpact();
              context.push('/roommates');
            },
            icon: const Icon(
              Icons.people_alt_rounded,
              size: 16,
              color: AppColors.success,
            ),
            label: const Text(
              'Roomies',
              style: TextStyle(
                color: AppColors.success,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.map_outlined),
            tooltip: 'Map View',
            onPressed: () {
              HapticFeedback.lightImpact();
              context.push('/map');
            },
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Column(
        children: [
          // ── Search & Filter Bar ──
          Container(
            color: plaza.bg,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.06)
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
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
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
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            onChanged: (val) {
                              _debounce?.cancel();
                              _debounce = Timer(
                                const Duration(milliseconds: 300),
                                () {
                                  filtersNotifier.state = filters.copyWith(
                                    searchQuery: val,
                                  );
                                },
                              );
                            },
                            style: const TextStyle(fontSize: 14),
                            decoration: InputDecoration(
                              hintText: 'Search lodges, streets, landmarks...',
                              hintStyle: TextStyle(
                                color: plaza.textSecondary,
                                fontSize: 13,
                              ),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 10,
                              ),
                            ),
                          ),
                        ),
                        if (_searchController.text.isNotEmpty)
                          GestureDetector(
                            onTap: () {
                              _searchController.clear();
                              filtersNotifier.state = filters.copyWith(
                                searchQuery: '',
                              );
                            },
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: AppSpacing.xs,
                              ),
                              child: Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: Colors.grey,
                              ),
                            ),
                          ),
                        InkWell(
                          onTap: () => _openFiltersSheet(context),
                          borderRadius: BorderRadius.circular(24),
                          child: Container(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            decoration: BoxDecoration(
                              color:
                                  (filters.verifiedOnly ||
                                      filters.noSuddenIncrement)
                                  ? plaza.accent
                                  : (isDark
                                        ? Colors.white10
                                        : Colors.black.withValues(alpha: 0.05)),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.tune_rounded,
                              size: 16,
                              color:
                                  (filters.verifiedOnly ||
                                      filters.noSuddenIncrement)
                                  ? Colors.white
                                  : (isDark ? Colors.white : Colors.black),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Category Tabs (Verdant Capsule Pills) ──
                SizedBox(
                  height: 38,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children: [
                      _CategoryTab(
                        label: 'All',
                        id: 'All',
                        isSelected: filters.category == 'All' && !filters.verifiedOnly,
                        onTap: () => filtersNotifier.state = filters.copyWith(category: 'All'),
                        isDark: isDark,
                      ),
                      _CategoryTab(
                        label: 'Hostels',
                        id: 'self_contained',
                        isSelected: filters.category == 'self_contained',
                        onTap: () => filtersNotifier.state = filters.copyWith(category: 'self_contained'),
                        isDark: isDark,
                      ),
                      _CategoryTab(
                        label: 'Apartments',
                        id: 'apartment',
                        isSelected: filters.category == 'apartment',
                        onTap: () => filtersNotifier.state = filters.copyWith(category: 'apartment'),
                        isDark: isDark,
                      ),
                      _CategoryTab(
                        label: 'Rooms',
                        id: 'single_room',
                        isSelected: filters.category == 'single_room',
                        onTap: () => filtersNotifier.state = filters.copyWith(category: 'single_room'),
                        isDark: isDark,
                      ),
                      _CategoryTab(
                        label: 'Verified Only',
                        id: '__verified__',
                        isSelected: filters.verifiedOnly,
                        onTap: () => filtersNotifier.state = filters.copyWith(
                          verifiedOnly: !filters.verifiedOnly,
                        ),
                        isDark: isDark,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Divider(
                  height: 1,
                  color: isDark
                      ? Colors.white10
                      : Colors.black.withValues(alpha: 0.05),
                ),
              ],
            ),
          ),

          // ── Feed ──
          Expanded(
            child: RefreshIndicator(
              color: plaza.accent,
              onRefresh: () async {
                await ref.read(paginatedHousingProvider.notifier).refresh();
              },
              child: listingsState.when(
                data: (listings) {
                  if (listings.isEmpty) {
                    final isFiltered = filters.searchQuery.isNotEmpty ||
                        filters.category != 'All' ||
                        filters.verifiedOnly ||
                        filters.noSuddenIncrement;
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(
                          height: MediaQuery.of(context).size.height * 0.58,
                          child: PlazaEmptyState(
                            title: isFiltered ? 'No lodges match your filters' : 'No verified hostels listed yet',
                            subtitle: isFiltered
                                ? 'Try clearing your category, search, or verification filters to see more student hostels.'
                                : 'Zero agent fees, verified campus accommodations. Be the first to list a student apartment!',
                            icon: isFiltered ? Icons.filter_alt_off_rounded : Icons.apartment_rounded,
                            actionLabel: isFiltered ? 'Reset Filters' : 'List a Hostel / Lodge',
                            actionIcon: isFiltered ? Icons.refresh_rounded : Icons.add_rounded,
                            onAction: () {
                              HapticFeedback.lightImpact();
                              if (isFiltered) {
                                _searchController.clear();
                                filtersNotifier.state = HousingFilters();
                              } else {
                                context.push('/create-listing');
                              }
                            },
                            secondaryActionLabel: isFiltered ? 'List a Hostel Instead' : null,
                            onSecondaryAction: isFiltered
                                ? () {
                                    HapticFeedback.lightImpact();
                                    context.push('/create-listing');
                                  }
                                : null,
                          ),
                        ),
                      ],
                    );
                  }

                  final paginatedState = ref.watch(paginatedHousingProvider);
                  final screenWidth = MediaQuery.of(context).size.width;

                  if (screenWidth > 700) {
                    return GridView.builder(
                      controller: _scrollController,
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 18,
                        mainAxisSpacing: 18,
                        childAspectRatio: 0.96,
                      ),
                      itemCount: listings.length,
                      itemBuilder: (context, index) {
                        return _AirbnbListingCard(listing: listings[index]);
                      },
                    );
                  }

                  return ListView.builder(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
                    itemCount: listings.length + (paginatedState.isLoadingMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == listings.length) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Center(
                            child: SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        );
                      }
                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
                        child: _AirbnbListingCard(listing: listings[index]),
                      );
                    },
                  );
                },
                loading: () => ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 3,
                  itemBuilder: (_, _) => const PlazaHousingSkeletonCard(),
                ),
                error: (err, _) => PlazaErrorView(message: err.toString()),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: canListPlace
          ? FloatingActionButton.extended(
              onPressed: () {
                HapticFeedback.mediumImpact();
                context.push('/create-listing');
              },
              backgroundColor: plaza.accent,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_home_work_rounded),
              label: const Text(
                'List a place',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
            )
          : null,
    );
  }
}

// ── Category Tab Widget (Capsule Pill) ──
class _CategoryTab extends StatelessWidget {
  final String label;
  final String id;
  final bool isSelected;
  final VoidCallback onTap;
  final bool isDark;

  const _CategoryTab({
    required this.label,
    required this.id,
    required this.isSelected,
    required this.onTap,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? plaza.accent
              : (isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? plaza.accent
                : (isDark ? Colors.white12 : const Color(0xFFE9E1D5)),
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected
                  ? Colors.white
                  : (isDark ? Colors.white70 : const Color(0xFF1C1917)),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Housing Listing Card ──
class _AirbnbListingCard extends ConsumerStatefulWidget {
  final HousingListing listing;
  const _AirbnbListingCard({required this.listing});

  @override
  ConsumerState<_AirbnbListingCard> createState() => _AirbnbListingCardState();
}

class _AirbnbListingCardState extends ConsumerState<_AirbnbListingCard> {
  int _activePhotoIndex = 0;
  final PageController _pageController = PageController();

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: () =>
          context.push('/listing/${widget.listing.id}', extra: widget.listing),
      borderRadius: BorderRadius.circular(24),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
          borderRadius: BorderRadius.circular(24),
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
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image Carousel
            Stack(
              children: [
                SizedBox(
                  height: 200,
                  width: double.infinity,
                  child: widget.listing.photos.isNotEmpty
                      ? PageView.builder(
                          controller: _pageController,
                          onPageChanged: (idx) =>
                              setState(() => _activePhotoIndex = idx),
                          itemCount: widget.listing.photos.length,
                          itemBuilder: (context, index) {
                            return PlazaImage(
                              imageUrl: widget.listing.photos[index],
                              width: double.infinity,
                              height: 200,
                              category: PlazaImageCategory.housing,
                              fallbackLabel: widget.listing.title,
                            );
                          },
                        )
                      : PlazaImage(
                          imageUrl: null,
                          width: double.infinity,
                          height: 200,
                          category: PlazaImageCategory.housing,
                          fallbackLabel: widget.listing.title,
                        ),
                ),

                // Top badges row
                Positioned(
                  top: 12,
                  left: 12,
                  child: Row(
                    children: [
                      if (widget.listing.isVerified)
                        Container(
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
                      if (widget.listing.noSuddenIncrement) ...[
                        const SizedBox(width: 6),
                        const PlazaBadge(
                          label: 'Rent Stable',
                          style: PlazaBadgeStyle.success,
                          onSurface: true,
                        ),
                      ],
                    ],
                  ),
                ),

                // Save Favorite Button
                Positioned(
                  top: 12,
                  right: 12,
                  child: Consumer(
                    builder: (context, ref, _) {
                      final isSaved = ref.watch(
                        isFavoriteProvider(widget.listing.id),
                      );
                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          if (isSaved) {
                            ref
                                .read(toggleFavoriteControllerProvider.notifier)
                                .toggle(widget.listing.id, 'housing', true);
                          } else {
                            SaveToCollectionSheet.show(
                              context,
                              widget.listing.id,
                              'housing',
                            );
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.5),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isSaved ? Icons.favorite : Icons.favorite_border,
                            color: isSaved ? AppColors.error : Colors.white,
                            size: 18,
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // Carousel Dots
                if (widget.listing.photos.length > 1)
                  Positioned(
                    bottom: 10,
                    left: 0,
                    right: 0,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        widget.listing.photos.length,
                        (index) => Container(
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          width: _activePhotoIndex == index ? 14 : 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: _activePhotoIndex == index
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),

            // Card Body Details
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              PlazaCurrency.format(
                                widget.listing.rentAmount,
                                period: widget.listing.rentPeriod,
                              ),
                              style: TextStyle(
                                color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                                fontWeight: FontWeight.w900,
                                fontSize: 17,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              widget.listing.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Icon(
                                  Icons.location_on_rounded,
                                  size: 13,
                                  color: plaza.accent,
                                ),
                                const SizedBox(width: 3),
                                Expanded(
                                  child: Text(
                                    widget.listing.address ?? 'FULAFIA Environs',
                                    style: TextStyle(
                                      color: plaza.textSecondary,
                                      fontSize: 12,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Consumer(
                                  builder: (context, ref, _) {
                                    if (widget.listing.latitude != null &&
                                        widget.listing.longitude != null) {
                                      final activeCampus = ref.watch(activeCampusProvider);
                                      final campusDist = LocationUtils.distanceToCampusInKm(
                                        lat: widget.listing.latitude!,
                                        lng: widget.listing.longitude!,
                                        campus: activeCampus,
                                      );
                                      if (campusDist != null) {
                                        return Text(
                                          LocationUtils.formatDistance(campusDist),
                                          style: TextStyle(
                                            color: plaza.accent,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        );
                                      }
                                    }
                                    return const SizedBox.shrink();
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      InkWell(
                        onTap: () async {
                          HapticFeedback.mediumImpact();
                          final photoUrl = widget.listing.photos.isNotEmpty
                              ? widget.listing.photos.first
                              : '';
                          final convId = await ref
                              .read(startChatControllerProvider.notifier)
                              .startChat(
                                listingId: widget.listing.id,
                                listingType: 'housing',
                                ownerId: widget.listing.ownerId,
                                initialMessage:
                                    '[INQUIRY:housing|${widget.listing.id}|${widget.listing.title}|₦${widget.listing.rentAmount}/${widget.listing.rentPeriod}|$photoUrl]',
                              );
                          if (convId != null && context.mounted) {
                            context.push(
                              '/chat/$convId',
                              extra: 'Housing Inquiry: ${widget.listing.title}',
                            );
                          }
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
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
                  if (widget.listing.amenities.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: widget.listing.amenities.take(3).map((a) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.05)
                                : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            a,
                            style: TextStyle(
                              fontSize: 10,
                              color: plaza.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                      }).toList(),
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

// ── Advanced Housing Filters Sheet ──
class _HousingFiltersBottomSheet extends ConsumerStatefulWidget {
  const _HousingFiltersBottomSheet();

  @override
  ConsumerState<_HousingFiltersBottomSheet> createState() =>
      _HousingFiltersBottomSheetState();
}

class _HousingFiltersBottomSheetState
    extends ConsumerState<_HousingFiltersBottomSheet> {
  RangeValues _priceRange = const RangeValues(50000, 350000);
  bool _verifiedOnly = false;
  bool _noSuddenIncrement = false;

  @override
  void initState() {
    super.initState();
    final f = ref.read(housingFiltersProvider);
    _verifiedOnly = f.verifiedOnly;
    _noSuddenIncrement = f.noSuddenIncrement;
  }

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currency = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey.shade900 : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Filter Hostels & Lodges',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
                ),
                TextButton(
                  onPressed: () {
                    ref.read(housingFiltersProvider.notifier).state =
                        HousingFilters();
                    Navigator.pop(context);
                  },
                  child: const Text(
                    'Reset',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),

            // Price range
            Text(
              'Price Range (${currency.format(_priceRange.start)} - ${currency.format(_priceRange.end)})',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            RangeSlider(
              values: _priceRange,
              min: 30000,
              max: 600000,
              divisions: 19,
              activeColor: plaza.accent,
              labels: RangeLabels(
                currency.format(_priceRange.start),
                currency.format(_priceRange.end),
              ),
              onChanged: (vals) => setState(() => _priceRange = vals),
            ),
            const SizedBox(height: AppSpacing.md),

            // Switches
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Verified Landlords Only',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              subtitle: const Text(
                'Only show listings verified by student ambassadors',
                style: TextStyle(fontSize: 12),
              ),
              value: _verifiedOnly,
              activeThumbColor: plaza.accent,
              onChanged: (val) => setState(() => _verifiedOnly = val),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Stable Rent Pledge',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              subtitle: const Text(
                'Guaranteed no sudden mid-session rent hike',
                style: TextStyle(fontSize: 12),
              ),
              value: _noSuddenIncrement,
              activeThumbColor: plaza.accent,
              onChanged: (val) => setState(() => _noSuddenIncrement = val),
            ),
            const SizedBox(height: AppSpacing.xl),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  final cur = ref.read(housingFiltersProvider);
                  ref.read(housingFiltersProvider.notifier).state = cur
                      .copyWith(
                        verifiedOnly: _verifiedOnly,
                        noSuddenIncrement: _noSuddenIncrement,
                      );
                  Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: plaza.accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Apply Filters',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
