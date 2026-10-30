import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_shadows.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/utils/currency_helper.dart';
import 'package:plaza/shared/widgets/campus_button.dart';
import 'package:plaza/shared/widgets/campus_empty_state.dart';
import 'package:plaza/shared/widgets/campus_skeleton.dart';
import 'package:plaza/shared/widgets/plaza_image.dart';
import '../../features/housing/providers/housing_provider.dart';
import '../../features/housing/models/housing_listing.dart';
import '../../features/marketplace/providers/marketplace_provider.dart';
import '../../features/marketplace/models/marketplace_listing.dart';
import '../../features/food/providers/food_provider.dart';
import '../../features/food/models/food_model.dart';
import '../../features/academics/providers/academic_provider.dart';
import '../../features/academics/models/academic_material.dart';
import '../../features/roommates/providers/roommate_provider.dart';
import '../../features/roommates/models/roommate_model.dart';

final searchQueryProvider = StateProvider.autoDispose<String>((ref) => '');
final searchCategoryFilterProvider = StateProvider.autoDispose<String>((ref) => 'All');
final searchMaxPriceProvider = StateProvider.autoDispose<double>((ref) => 1000000.0);
final searchVerifiedOnlyProvider = StateProvider.autoDispose<bool>((ref) => false);
final recentSearchesProvider = StateProvider<List<String>>((ref) => ['Self Contain', 'Laptops', 'Mini Generator', 'Reading Chair']);

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounceTimer;

  final List<String> _trendingSearches = [
    'Self Contain near Gate',
    'HP Laptop',
    'Study Desk',
    'Standing Fan',
    'Single Room',
    'iPhone',
    'Mini Fridge',
  ];

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String val) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        ref.read(searchQueryProvider.notifier).state = val.trim();
      }
    });
  }

  void _executeSearch(String query) {
    _debounceTimer?.cancel();
    _searchController.text = query;
    ref.read(searchQueryProvider.notifier).state = query;
    final current = ref.read(recentSearchesProvider);
    if (!current.contains(query)) {
      ref.read(recentSearchesProvider.notifier).state = [query, ...current.take(6)];
    }
  }

  void _showFilterSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Consumer(
        builder: (context, ref, child) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final currentType = ref.watch(searchCategoryFilterProvider);
          final currentMaxPrice = ref.watch(searchMaxPriceProvider);
          final currentVerified = ref.watch(searchVerifiedOnlyProvider);

          final cardBg = isDark ? CampusColors.surfaceDark : CampusColors.surface;
          final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
          final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
          final borderColor = isDark ? CampusColors.borderDark : CampusColors.border;

          return Container(
            padding: const EdgeInsets.fromLTRB(CampusSpacing.xl, 20, CampusSpacing.xl, 40),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(CampusRadius.xxl)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black12,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: CampusSpacing.lg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Filter Search', style: CampusTextStyles.headingMD(color: textPrimary)),
                    TextButton(
                      onPressed: () {
                        ref.read(searchCategoryFilterProvider.notifier).state = 'All';
                        ref.read(searchMaxPriceProvider.notifier).state = 1000000.0;
                        ref.read(searchVerifiedOnlyProvider.notifier).state = false;
                      },
                      child: Text('Reset', style: CampusTextStyles.labelMD(color: CampusColors.amber)),
                    ),
                  ],
                ),
                const SizedBox(height: CampusSpacing.md),

                // Type
                Text('Category Type', style: CampusTextStyles.headingSM(color: textPrimary)),
                const SizedBox(height: CampusSpacing.sm),
                Wrap(
                  spacing: CampusSpacing.sm,
                  runSpacing: CampusSpacing.sm,
                  children: [
                    _buildModalTypeChip(ref, 'All', 'All', currentType, isDark, borderColor, textSecondary),
                    _buildModalTypeChip(ref, 'Hostels', 'housing', currentType, isDark, borderColor, textSecondary),
                    _buildModalTypeChip(ref, 'Marketplace', 'marketplace', currentType, isDark, borderColor, textSecondary),
                    _buildModalTypeChip(ref, 'Food 🍲', 'food', currentType, isDark, borderColor, textSecondary),
                    _buildModalTypeChip(ref, 'Study Vault 📚', 'academics', currentType, isDark, borderColor, textSecondary),
                    _buildModalTypeChip(ref, 'Roommates 🤝', 'roommates', currentType, isDark, borderColor, textSecondary),
                  ],
                ),
                const SizedBox(height: CampusSpacing.xl),

                // Max Price
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Max Price Budget', style: CampusTextStyles.headingSM(color: textPrimary)),
                    Text(
                      currentMaxPrice >= 1000000 ? 'Any Budget' : PlazaCurrency.format(currentMaxPrice.toInt()),
                      style: CampusTextStyles.labelMD(color: CampusColors.amber),
                    ),
                  ],
                ),
                Slider(
                  value: currentMaxPrice,
                  min: 5000,
                  max: 1000000,
                  divisions: 20,
                  activeColor: CampusColors.amber,
                  inactiveColor: isDark ? Colors.white12 : Colors.black12,
                  onChanged: (val) {
                    ref.read(searchMaxPriceProvider.notifier).state = val;
                  },
                ),
                const SizedBox(height: CampusSpacing.md),

                // Verified Only Switch
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md, vertical: CampusSpacing.sm),
                  decoration: BoxDecoration(
                    color: isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(CampusRadius.lg),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.verified_rounded, color: CampusColors.amber, size: 20),
                          const SizedBox(width: CampusSpacing.sm),
                          Text('Verified Listings Only', style: CampusTextStyles.labelMD(color: textPrimary)),
                        ],
                      ),
                      Switch(
                        value: currentVerified,
                        activeThumbColor: CampusColors.amber,
                        activeTrackColor: CampusColors.amber.withValues(alpha: 0.3),
                        onChanged: (val) {
                          ref.read(searchVerifiedOnlyProvider.notifier).state = val;
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: CampusSpacing.xl),

                SizedBox(
                  width: double.infinity,
                  child: CampusButton(
                    label: 'Apply Filters',
                    onTap: () => Navigator.pop(context),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildModalTypeChip(WidgetRef ref, String label, String value, String current, bool isDark, Color borderColor, Color textSecondary) {
    final isSelected = current == value;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        ref.read(searchCategoryFilterProvider.notifier).state = value;
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md, vertical: CampusSpacing.xs + 2),
        decoration: BoxDecoration(
          color: isSelected
              ? CampusColors.amber
              : (isDark ? CampusColors.surfaceDark : CampusColors.surface),
          borderRadius: BorderRadius.circular(CampusRadius.full),
          border: Border.all(color: isSelected ? CampusColors.amber : borderColor),
        ),
        child: Text(
          label,
          style: CampusTextStyles.labelSM(
            color: isSelected ? Colors.white : textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildQuickCategoryChip(String label, String value, String current, bool isDark, Color borderColor, Color textSecondary) {
    final isSelected = current == value;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        ref.read(searchCategoryFilterProvider.notifier).state = value;
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? CampusColors.amber
              : (isDark ? CampusColors.surfaceDark : CampusColors.surface),
          borderRadius: BorderRadius.circular(CampusRadius.full),
          border: Border.all(color: isSelected ? CampusColors.amber : borderColor),
        ),
        child: Center(
          child: Text(
            label,
            style: CampusTextStyles.labelMD(
              color: isSelected ? Colors.white : textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final query = ref.watch(searchQueryProvider);
    final typeFilter = ref.watch(searchCategoryFilterProvider);
    final maxPrice = ref.watch(searchMaxPriceProvider);
    final verifiedOnly = ref.watch(searchVerifiedOnlyProvider);

    final needHousing = query.isNotEmpty && (typeFilter == 'All' || typeFilter == 'housing');
    final needMarketplace = query.isNotEmpty && (typeFilter == 'All' || typeFilter == 'marketplace');
    final needFood = query.isNotEmpty && (typeFilter == 'All' || typeFilter == 'food');
    final needAcademics = query.isNotEmpty && (typeFilter == 'All' || typeFilter == 'academics');
    final needRoommates = query.isNotEmpty && (typeFilter == 'All' || typeFilter == 'roommates');

    final housingAsync = needHousing ? ref.watch(listingsProvider) : const AsyncValue.data(<HousingListing>[]);
    final marketplaceAsync = needMarketplace ? ref.watch(marketplaceListingsProvider((query: '', category: 'All'))) : const AsyncValue.data(<MarketplaceListing>[]);
    final foodAsync = needFood ? ref.watch(foodFeedProvider) : const AsyncValue.data(<FoodItem>[]);
    final academicsAsync = needAcademics ? ref.watch(academicMaterialsFeedProvider) : const AsyncValue.data(<AcademicMaterial>[]);
    final roommatesAsync = needRoommates ? ref.watch(roommateFeedProvider) : const AsyncValue.data(<RoommateRequest>[]);

    final bgColor = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final borderColor = isDark ? CampusColors.borderDark : CampusColors.border;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: textPrimary),
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
        ),
        title: Container(
          height: 44,
          decoration: BoxDecoration(
            color: isDark ? CampusColors.surfaceDark : CampusColors.surface,
            borderRadius: BorderRadius.circular(CampusRadius.lg),
            border: Border.all(color: borderColor),
          ),
          child: TextField(
            controller: _searchController,
            autofocus: true,
            style: CampusTextStyles.bodyMD(color: textPrimary),
            decoration: InputDecoration(
              hintText: 'Search hostels, laptops, books...',
              hintStyle: CampusTextStyles.bodyMD(color: textSecondary),
              prefixIcon: Icon(Icons.search_rounded, size: 20, color: textSecondary),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              suffixIcon: query.isNotEmpty
                  ? IconButton(
                      icon: Icon(Icons.close_rounded, size: 18, color: textSecondary),
                      onPressed: () {
                        _debounceTimer?.cancel();
                        _searchController.clear();
                        ref.read(searchQueryProvider.notifier).state = '';
                      },
                    )
                  : null,
            ),
            onChanged: _onSearchChanged,
            onSubmitted: (val) {
              _debounceTimer?.cancel();
              _executeSearch(val.trim());
            },
          ),
        ),
        actions: [
          IconButton(
            icon: Stack(
              children: [
                Icon(Icons.tune_rounded, color: textPrimary),
                if (typeFilter != 'All' || maxPrice < 1000000 || verifiedOnly)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(color: CampusColors.amber, shape: BoxShape.circle),
                    ),
                  ),
              ],
            ),
            tooltip: 'Filter',
            onPressed: () => _showFilterSheet(context),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(42),
          child: Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg, vertical: 4),
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _buildQuickCategoryChip('All Categories', 'All', typeFilter, isDark, borderColor, textSecondary),
                const SizedBox(width: CampusSpacing.sm),
                _buildQuickCategoryChip('Hostels', 'housing', typeFilter, isDark, borderColor, textSecondary),
                const SizedBox(width: CampusSpacing.sm),
                _buildQuickCategoryChip('Marketplace', 'marketplace', typeFilter, isDark, borderColor, textSecondary),
                const SizedBox(width: CampusSpacing.sm),
                _buildQuickCategoryChip('Food 🍲', 'food', typeFilter, isDark, borderColor, textSecondary),
                const SizedBox(width: CampusSpacing.sm),
                _buildQuickCategoryChip('Past Questions 📚', 'academics', typeFilter, isDark, borderColor, textSecondary),
                const SizedBox(width: CampusSpacing.sm),
                _buildQuickCategoryChip('Roommates 🤝', 'roommates', typeFilter, isDark, borderColor, textSecondary),
              ],
            ),
          ),
        ),
      ),
      body: query.isEmpty
          ? _buildDiscoveryState(context, isDark, textPrimary, textSecondary, borderColor)
          : _buildSearchResults(
              context,
              query,
              housingAsync,
              marketplaceAsync,
              foodAsync,
              academicsAsync,
              roommatesAsync,
              typeFilter,
              maxPrice,
              verifiedOnly,
              isDark,
              textPrimary,
              textSecondary,
              borderColor,
            ),
    );
  }

  // ── IDLE / DISCOVERY STATE ──
  Widget _buildDiscoveryState(BuildContext context, bool isDark, Color textPrimary, Color textSecondary, Color borderColor) {
    final recentSearches = ref.watch(recentSearchesProvider);

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(CampusSpacing.lg),
      children: [
        // Recent Searches
        if (recentSearches.isNotEmpty) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Recent Searches', style: CampusTextStyles.headingSM(color: textPrimary)),
              TextButton(
                onPressed: () => ref.read(recentSearchesProvider.notifier).state = [],
                child: Text('Clear', style: CampusTextStyles.labelMD(color: textSecondary)),
              ),
            ],
          ),
          const SizedBox(height: CampusSpacing.sm),
          Wrap(
            spacing: CampusSpacing.sm,
            runSpacing: CampusSpacing.sm,
            children: recentSearches.map((item) {
              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  _executeSearch(item);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md, vertical: CampusSpacing.xs + 2),
                  decoration: BoxDecoration(
                    color: isDark ? CampusColors.surfaceDark : CampusColors.surface,
                    borderRadius: BorderRadius.circular(CampusRadius.full),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.history_rounded, size: 16, color: textSecondary),
                      const SizedBox(width: 6),
                      Text(item, style: CampusTextStyles.labelMD(color: textPrimary)),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: CampusSpacing.xl),
        ],

        // Trending on FULAFIA
        Text('Trending on Campus 🔥', style: CampusTextStyles.headingSM(color: textPrimary)),
        const SizedBox(height: CampusSpacing.sm),
        Wrap(
          spacing: CampusSpacing.sm,
          runSpacing: CampusSpacing.sm,
          children: _trendingSearches.map((trend) {
            return GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                _executeSearch(trend);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md, vertical: CampusSpacing.xs + 2),
                decoration: BoxDecoration(
                  color: CampusColors.amber.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(CampusRadius.full),
                  border: Border.all(color: CampusColors.amber.withValues(alpha: 0.25)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.trending_up_rounded, size: 16, color: CampusColors.amber),
                    const SizedBox(width: 6),
                    Text(
                      trend,
                      style: CampusTextStyles.labelMD(color: CampusColors.amber),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: CampusSpacing.xxl),

        // Quick Categories Banner
        Text('Browse by Category', style: CampusTextStyles.headingSM(color: textPrimary)),
        const SizedBox(height: CampusSpacing.sm),
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () => _executeSearch('Hostel'),
                child: Container(
                  padding: const EdgeInsets.all(CampusSpacing.lg),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF1B4332), Color(0xFF2D6A4F)]),
                    borderRadius: BorderRadius.circular(CampusRadius.xl),
                    boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.house_rounded, color: Colors.white, size: 28),
                      const SizedBox(height: CampusSpacing.md),
                      Text('Housing & Rooms', style: CampusTextStyles.headingSM(color: Colors.white)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: CampusSpacing.md),
            Expanded(
              child: GestureDetector(
                onTap: () => _executeSearch('Tech'),
                child: Container(
                  padding: const EdgeInsets.all(CampusSpacing.lg),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [CampusColors.amber, Color(0xFFA05C00)]),
                    borderRadius: BorderRadius.circular(CampusRadius.xl),
                    boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.shopping_bag_rounded, color: Colors.white, size: 28),
                      const SizedBox(height: CampusSpacing.md),
                      Text('Campus Store', style: CampusTextStyles.headingSM(color: Colors.white)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── SEARCH RESULTS ──
  Widget _buildSearchResults(
    BuildContext context,
    String query,
    AsyncValue<List<HousingListing>> housingAsync,
    AsyncValue<List<MarketplaceListing>> marketplaceAsync,
    AsyncValue<List<FoodItem>> foodAsync,
    AsyncValue<List<AcademicMaterial>> academicsAsync,
    AsyncValue<List<RoommateRequest>> roommatesAsync,
    String typeFilter,
    double maxPrice,
    bool verifiedOnly,
    bool isDark,
    Color textPrimary,
    Color textSecondary,
    Color borderColor,
  ) {
    if (housingAsync.isLoading || marketplaceAsync.isLoading || foodAsync.isLoading || academicsAsync.isLoading || roommatesAsync.isLoading) {
      return ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.md, CampusSpacing.lg, 100),
        children: const [
          CampusSkeleton(height: 90, borderRadius: CampusRadius.lg),
          SizedBox(height: CampusSpacing.md),
          CampusSkeleton(height: 90, borderRadius: CampusRadius.lg),
        ],
      );
    }

    final housingListings = housingAsync.valueOrNull ?? [];
    final marketplaceListings = marketplaceAsync.valueOrNull ?? [];
    final foodItems = foodAsync.valueOrNull ?? [];
    final academicMaterials = academicsAsync.valueOrNull ?? [];
    final roommateRequests = roommatesAsync.valueOrNull ?? [];
    final q = query.toLowerCase();

    final filteredHousing = (typeFilter != 'All' && typeFilter != 'housing')
        ? <HousingListing>[]
        : housingListings.where((h) {
            final matchesQuery = h.title.toLowerCase().contains(q) ||
                (h.address?.toLowerCase().contains(q) ?? false) ||
                h.category.toLowerCase().contains(q);
            final matchesPrice = h.rentAmount <= maxPrice;
            final matchesVerified = !verifiedOnly || h.isVerified;
            return matchesQuery && matchesPrice && matchesVerified;
          }).toList();

    final filteredMarketplace = (typeFilter != 'All' && typeFilter != 'marketplace')
        ? <MarketplaceListing>[]
        : marketplaceListings.where((m) {
            final matchesQuery = m.title.toLowerCase().contains(q) ||
                m.category.toLowerCase().contains(q) ||
                (m.description?.toLowerCase().contains(q) ?? false);
            final matchesPrice = m.price <= maxPrice;
            return matchesQuery && matchesPrice;
          }).toList();

    final filteredFood = (typeFilter != 'All' && typeFilter != 'food')
        ? <FoodItem>[]
        : foodItems.where((f) {
            final matchesQuery = f.name.toLowerCase().contains(q) ||
                f.kitchenName.toLowerCase().contains(q) ||
                f.description.toLowerCase().contains(q) ||
                f.category.displayName.toLowerCase().contains(q);
            final matchesPrice = f.price <= maxPrice;
            return matchesQuery && matchesPrice;
          }).toList();

    final filteredAcademics = (typeFilter != 'All' && typeFilter != 'academics')
        ? <AcademicMaterial>[]
        : academicMaterials.where((a) {
            final matchesQuery = a.courseCode.toLowerCase().contains(q) ||
                a.courseTitle.toLowerCase().contains(q) ||
                a.faculty.toLowerCase().contains(q) ||
                a.department.toLowerCase().contains(q) ||
                a.materialType.displayName.toLowerCase().contains(q) ||
                a.description.toLowerCase().contains(q);
            return matchesQuery;
          }).toList();

    final filteredRoommates = (typeFilter != 'All' && typeFilter != 'roommates')
        ? <RoommateRequest>[]
        : roommateRequests.where((r) {
            final matchesQuery = r.userName.toLowerCase().contains(q) ||
                r.preferredLocation.toLowerCase().contains(q) ||
                r.roomType.toLowerCase().contains(q) ||
                (r.department?.toLowerCase().contains(q) ?? false) ||
                (r.faculty?.toLowerCase().contains(q) ?? false) ||
                r.bioNote.toLowerCase().contains(q);
            final matchesPrice = r.budgetMax <= maxPrice;
            final matchesVerified = !verifiedOnly || r.isVerified;
            return matchesQuery && matchesPrice && matchesVerified;
          }).toList();

    final hasAnyResults = filteredHousing.isNotEmpty ||
        filteredMarketplace.isNotEmpty ||
        filteredFood.isNotEmpty ||
        filteredAcademics.isNotEmpty ||
        filteredRoommates.isNotEmpty;

    if (!hasAnyResults) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(CampusSpacing.xxl),
          child: CampusEmptyState(
            icon: Icons.search_off_rounded,
            title: 'No Results for "$query"',
            body: 'No campus items or listings match your current keywords or filter criteria. Try adjusting your search or clearing filters.',
            ctaLabel: 'Clear Search',
            onCta: () {
              _searchController.clear();
              ref.read(searchQueryProvider.notifier).state = '';
              ref.read(searchCategoryFilterProvider.notifier).state = 'All';
              ref.read(searchMaxPriceProvider.notifier).state = 1000000.0;
              ref.read(searchVerifiedOnlyProvider.notifier).state = false;
            },
          ),
        ),
      );
    }

    final cardBg = isDark ? CampusColors.surfaceDark : CampusColors.surface;

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.sm, CampusSpacing.lg, 100),
      children: [
        // Housing Matches
        if (filteredHousing.isNotEmpty) ...[
          Row(
            children: [
              const Icon(Icons.house_rounded, color: CampusColors.amber, size: 20),
              const SizedBox(width: CampusSpacing.sm),
              Text('Housing Listings (${filteredHousing.length})', style: CampusTextStyles.headingSM(color: textPrimary)),
            ],
          ),
          const SizedBox(height: CampusSpacing.sm),
          ...filteredHousing.map((h) {
            return GestureDetector(
              onTap: () => context.push('/listing/${h.id}', extra: h),
              child: Container(
                margin: const EdgeInsets.only(bottom: CampusSpacing.md),
                padding: const EdgeInsets.all(CampusSpacing.md),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(CampusRadius.lg),
                  border: Border.all(color: borderColor),
                  boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
                ),
                child: Row(
                  children: [
                    PlazaImage(
                      imageUrl: h.photos.isNotEmpty ? h.photos.first : null,
                      width: 72,
                      height: 72,
                      borderRadius: BorderRadius.circular(CampusRadius.md),
                      category: PlazaImageCategory.housing,
                      fallbackLabel: h.title,
                    ),
                    const SizedBox(width: CampusSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            h.title,
                            style: CampusTextStyles.headingSM(color: textPrimary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            h.address ?? 'FULAFIA Environs',
                            style: CampusTextStyles.bodySM(color: textSecondary),
                            maxLines: 1,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            PlazaCurrency.format(h.rentAmount, period: h.rentPeriod),
                            style: CampusTextStyles.price(color: CampusColors.amber),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: textSecondary),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: CampusSpacing.lg),
        ],

        // Marketplace Matches
        if (filteredMarketplace.isNotEmpty) ...[
          Row(
            children: [
              const Icon(Icons.shopping_bag_rounded, color: CampusColors.amber, size: 20),
              const SizedBox(width: CampusSpacing.sm),
              Text('Marketplace Items (${filteredMarketplace.length})', style: CampusTextStyles.headingSM(color: textPrimary)),
            ],
          ),
          const SizedBox(height: CampusSpacing.sm),
          ...filteredMarketplace.map((m) {
            return GestureDetector(
              onTap: () => context.push('/marketplace/${m.id}', extra: m),
              child: Container(
                margin: const EdgeInsets.only(bottom: CampusSpacing.md),
                padding: const EdgeInsets.all(CampusSpacing.md),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(CampusRadius.lg),
                  border: Border.all(color: borderColor),
                  boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
                ),
                child: Row(
                  children: [
                    PlazaImage(
                      imageUrl: m.photos.isNotEmpty ? m.photos.first : null,
                      width: 72,
                      height: 72,
                      borderRadius: BorderRadius.circular(CampusRadius.md),
                      category: PlazaImageCategory.marketplace,
                      fallbackLabel: m.title,
                    ),
                    const SizedBox(width: CampusSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.title,
                            style: CampusTextStyles.headingSM(color: textPrimary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            m.condition.replaceAll('_', ' ').toUpperCase(),
                            style: CampusTextStyles.labelSM(color: textSecondary),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            PlazaCurrency.format(m.price),
                            style: CampusTextStyles.price(color: CampusColors.amber),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: textSecondary),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: CampusSpacing.lg),
        ],

        // Food Matches
        if (filteredFood.isNotEmpty) ...[
          Row(
            children: [
              const Icon(Icons.restaurant_rounded, color: Color(0xFFEA580C), size: 20),
              const SizedBox(width: CampusSpacing.sm),
              Text('Campus Bites & Food (${filteredFood.length})', style: CampusTextStyles.headingSM(color: textPrimary)),
            ],
          ),
          const SizedBox(height: CampusSpacing.sm),
          ...filteredFood.map((f) {
            return GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                if (f.kitchenId.isNotEmpty) {
                  context.push('/kitchen/${f.kitchenId}');
                } else {
                  context.push('/food');
                }
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: CampusSpacing.md),
                padding: const EdgeInsets.all(CampusSpacing.md),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(CampusRadius.lg),
                  border: Border.all(color: borderColor),
                  boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
                ),
                child: Row(
                  children: [
                    PlazaImage(
                      imageUrl: f.photoUrl.isNotEmpty ? f.photoUrl : null,
                      width: 72,
                      height: 72,
                      borderRadius: BorderRadius.circular(CampusRadius.md),
                      category: PlazaImageCategory.food,
                      fallbackLabel: f.name,
                    ),
                    const SizedBox(width: CampusSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            f.name,
                            style: CampusTextStyles.headingSM(color: textPrimary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${f.kitchenName} • ⏱ ${f.prepTime}',
                            style: CampusTextStyles.bodySM(color: textSecondary),
                            maxLines: 1,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            PlazaCurrency.format(f.price),
                            style: CampusTextStyles.price(color: const Color(0xFFEA580C)),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: textSecondary),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: CampusSpacing.lg),
        ],

        // Academic Matches
        if (filteredAcademics.isNotEmpty) ...[
          Row(
            children: [
              const Icon(Icons.school_rounded, color: CampusColors.success, size: 20),
              const SizedBox(width: CampusSpacing.sm),
              Text('Study Vault & Past Questions (${filteredAcademics.length})', style: CampusTextStyles.headingSM(color: textPrimary)),
            ],
          ),
          const SizedBox(height: CampusSpacing.sm),
          ...filteredAcademics.map((a) {
            return GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                context.push('/academics/${a.id}', extra: a);
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: CampusSpacing.md),
                padding: const EdgeInsets.all(CampusSpacing.md),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(CampusRadius.lg),
                  border: Border.all(color: borderColor),
                  boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: CampusColors.success.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(CampusRadius.md),
                        border: Border.all(color: CampusColors.success.withValues(alpha: 0.25)),
                      ),
                      child: const Center(
                        child: Icon(Icons.menu_book_rounded, color: CampusColors.success, size: 30),
                      ),
                    ),
                    const SizedBox(width: CampusSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            a.courseCode,
                            style: CampusTextStyles.headingSM(color: textPrimary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${a.courseTitle} • ${a.department}',
                            style: CampusTextStyles.bodySM(color: textSecondary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: CampusColors.success.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  a.materialType.displayName,
                                  style: CampusTextStyles.labelSM(color: CampusColors.success),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${a.fileSize} • 👍 ${a.upvoteCount}',
                                style: CampusTextStyles.meta(color: textSecondary),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: textSecondary),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: CampusSpacing.lg),
        ],

        // Roommate Matches
        if (filteredRoommates.isNotEmpty) ...[
          Row(
            children: [
              const Icon(Icons.people_alt_rounded, color: Color(0xFF6366F1), size: 20),
              const SizedBox(width: CampusSpacing.sm),
              Text('Roommate Requests (${filteredRoommates.length})', style: CampusTextStyles.headingSM(color: textPrimary)),
            ],
          ),
          const SizedBox(height: CampusSpacing.sm),
          ...filteredRoommates.map((r) {
            return GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                context.push('/roommate/${r.id}', extra: r);
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: CampusSpacing.md),
                padding: const EdgeInsets.all(CampusSpacing.md),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(CampusRadius.lg),
                  border: Border.all(color: borderColor),
                  boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
                ),
                child: Row(
                  children: [
                    PlazaImage(
                      imageUrl: (r.photos.isNotEmpty ? r.photos.first : r.userAvatar),
                      width: 72,
                      height: 72,
                      borderRadius: BorderRadius.circular(CampusRadius.md),
                      category: PlazaImageCategory.avatar,
                      fallbackLabel: r.userName,
                    ),
                    const SizedBox(width: CampusSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  r.userName,
                                  style: CampusTextStyles.headingSM(color: textPrimary),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (r.isVerified) ...[
                                const SizedBox(width: 4),
                                const Icon(Icons.verified_rounded, size: 14, color: CampusColors.amber),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${r.roomType} • ${r.preferredLocation}',
                            style: CampusTextStyles.bodySM(color: textSecondary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Budget: ${PlazaCurrency.format(r.budgetMax)}/yr',
                            style: CampusTextStyles.labelMD(color: const Color(0xFF6366F1)),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: textSecondary),
                  ],
                ),
              ),
            );
          }),
        ],
      ],
    );
  }
}
