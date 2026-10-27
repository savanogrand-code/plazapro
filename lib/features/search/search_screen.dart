import 'package:flutter/material.dart';
import '../../shared/widgets/plaza_image.dart';
import '../../shared/widgets/plaza_empty_state.dart';
import '../../shared/widgets/plaza_skeleton.dart';
import '../../core/utils/currency_helper.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/app_theme.dart';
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
final searchCategoryFilterProvider = StateProvider.autoDispose<String>((ref) => 'All'); // All, housing, marketplace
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
    _searchController.dispose();
    super.dispose();
  }

  void _executeSearch(String query) {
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

          return Container(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
            decoration: BoxDecoration(
              color: isDark ? Colors.grey.shade900 : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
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
                      color: Colors.grey.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Filter Search', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    TextButton(
                      onPressed: () {
                        ref.read(searchCategoryFilterProvider.notifier).state = 'All';
                        ref.read(searchMaxPriceProvider.notifier).state = 1000000.0;
                        ref.read(searchVerifiedOnlyProvider.notifier).state = false;
                      },
                      child: const Text('Reset'),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Type
                const Text('Category Type', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildModalTypeChip(ref, 'All', 'All', currentType, isDark),
                    _buildModalTypeChip(ref, 'Hostels', 'housing', currentType, isDark),
                    _buildModalTypeChip(ref, 'Marketplace', 'marketplace', currentType, isDark),
                    _buildModalTypeChip(ref, 'Food 🍲', 'food', currentType, isDark),
                    _buildModalTypeChip(ref, 'Study Vault 📚', 'academics', currentType, isDark),
                    _buildModalTypeChip(ref, 'Roommates 🤝', 'roommates', currentType, isDark),
                  ],
                ),
                const SizedBox(height: 24),

                // Max Price
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Max Price Budget', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    Text(
                      currentMaxPrice >= 1000000 ? 'Any Budget' : PlazaCurrency.format(currentMaxPrice.toInt()),
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue),
                    ),
                  ],
                ),
                Slider(
                  value: currentMaxPrice,
                  min: 5000,
                  max: 1000000,
                  divisions: 20,
                  activeColor: Colors.blue,
                  onChanged: (val) {
                    ref.read(searchMaxPriceProvider.notifier).state = val;
                  },
                ),
                const SizedBox(height: 20),

                // Verified Only Switch
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.verified_rounded, color: Colors.blue, size: 20),
                          SizedBox(width: 10),
                          Text('Verified Listings Only', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        ],
                      ),
                      Switch(
                        value: currentVerified,
                        activeThumbColor: Colors.blue,
                        onChanged: (val) {
                          ref.read(searchVerifiedOnlyProvider.notifier).state = val;
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.shade600,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Apply Filters', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildModalTypeChip(WidgetRef ref, String label, String value, String current, bool isDark) {
    final isSelected = current == value;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        ref.read(searchCategoryFilterProvider.notifier).state = value;
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? Colors.white : Colors.black)
              : (isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.04)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: isSelected ? (isDark ? Colors.black : Colors.white) : (isDark ? Colors.white70 : Colors.black87),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickCategoryChip(String label, String value, String current, bool isDark) {
    final isSelected = current == value;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        ref.read(searchCategoryFilterProvider.notifier).state = value;
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? Colors.white : Colors.black)
              : (isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.04)),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? Colors.transparent
                : (isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.08)),
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              color: isSelected
                  ? (isDark ? Colors.black : Colors.white)
                  : (isDark ? Colors.white70 : Colors.black87),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final query = ref.watch(searchQueryProvider);
    final typeFilter = ref.watch(searchCategoryFilterProvider);
    final maxPrice = ref.watch(searchMaxPriceProvider);
    final verifiedOnly = ref.watch(searchVerifiedOnlyProvider);

    final housingAsync = ref.watch(listingsProvider);
    final marketplaceAsync = ref.watch(marketplaceListingsProvider((query: '', category: 'All')));
    final foodAsync = ref.watch(foodFeedProvider);
    final academicsAsync = ref.watch(academicMaterialsFeedProvider);
    final roommatesAsync = ref.watch(roommateFeedProvider);

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
        ),
        title: Container(
          height: 46,
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(14),
          ),
          child: TextField(
            controller: _searchController,
            autofocus: true,
            style: const TextStyle(fontSize: 15),
            decoration: InputDecoration(
              hintText: 'Search hostels, laptops, books...',
              hintStyle: TextStyle(color: plaza.textSecondary, fontSize: 14),
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              suffixIcon: query.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        ref.read(searchQueryProvider.notifier).state = '';
                      },
                    )
                  : null,
            ),
            onChanged: (val) => ref.read(searchQueryProvider.notifier).state = val,
          ),
        ),
        actions: [
          IconButton(
            icon: Stack(
              children: [
                const Icon(Icons.tune_rounded),
                if (typeFilter != 'All' || maxPrice < 1000000 || verifiedOnly)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(color: Colors.blue, shape: BoxShape.circle),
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
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _buildQuickCategoryChip('All Categories', 'All', typeFilter, isDark),
                const SizedBox(width: 8),
                _buildQuickCategoryChip('Hostels', 'housing', typeFilter, isDark),
                const SizedBox(width: 8),
                _buildQuickCategoryChip('Marketplace', 'marketplace', typeFilter, isDark),
                const SizedBox(width: 8),
                _buildQuickCategoryChip('Food 🍲', 'food', typeFilter, isDark),
                const SizedBox(width: 8),
                _buildQuickCategoryChip('Past Questions 📚', 'academics', typeFilter, isDark),
                const SizedBox(width: 8),
                _buildQuickCategoryChip('Roommates 🤝', 'roommates', typeFilter, isDark),
              ],
            ),
          ),
        ),
      ),
      body: query.isEmpty
          ? _buildDiscoveryState(context, isDark)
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
            ),
    );
  }

  // ── IDLE / DISCOVERY STATE ──
  Widget _buildDiscoveryState(BuildContext context, bool isDark) {
    final plaza = context.plaza;
    final recentSearches = ref.watch(recentSearchesProvider);

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(20),
      children: [
        // Recent Searches
        if (recentSearches.isNotEmpty) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Recent Searches', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              TextButton(
                onPressed: () => ref.read(recentSearchesProvider.notifier).state = [],
                child: Text('Clear', style: TextStyle(color: plaza.textSecondary, fontSize: 13)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: recentSearches.map((item) {
              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  _executeSearch(item);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.history_rounded, size: 16, color: plaza.textSecondary),
                      const SizedBox(width: 6),
                      Text(item, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 28),
        ],

        // Trending on FULAFIA
        const Text('Trending on Campus 🔥', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _trendingSearches.map((trend) {
            return GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                _executeSearch(trend);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.blue.withValues(alpha: 0.2)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.trending_up_rounded, size: 16, color: Colors.blue),
                    const SizedBox(width: 6),
                    Text(trend, style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold, fontSize: 13)),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 32),

        // Quick Categories Banner
        const Text('Browse by Category', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () => _executeSearch('Hostel'),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [Colors.blue.shade600, Colors.indigo.shade700]),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [BoxShadow(color: Colors.blue.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 4))],
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.house_rounded, color: Colors.white, size: 28),
                      SizedBox(height: 12),
                      Text('Housing & Rooms', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                onTap: () => _executeSearch('Tech'),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [Colors.orange.shade500, Colors.deepOrange.shade700]),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [BoxShadow(color: Colors.orange.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 4))],
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.shopping_bag_rounded, color: Colors.white, size: 28),
                      SizedBox(height: 12),
                      Text('Campus Store', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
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
  ) {
    final plaza = context.plaza;
    if (housingAsync.isLoading || marketplaceAsync.isLoading || foodAsync.isLoading || academicsAsync.isLoading || roommatesAsync.isLoading) {
      return ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
        children: const [
          PlazaHousingSkeletonCard(),
          SizedBox(height: 12),
          PlazaSkeletonCard(),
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
      return PlazaEmptyState(
        icon: Icons.search_off_rounded,
        title: 'No Results for "$query"',
        subtitle: 'No campus items or listings match your current keywords or filter criteria. Try adjusting your search or clearing filters.',
        actionLabel: 'Clear Search',
        onAction: () {
          _searchController.clear();
          ref.read(searchQueryProvider.notifier).state = '';
          ref.read(searchCategoryFilterProvider.notifier).state = 'All';
          ref.read(searchMaxPriceProvider.notifier).state = 1000000.0;
          ref.read(searchVerifiedOnlyProvider.notifier).state = false;
        },
      );
    }

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
      children: [
        // Housing Matches
        if (filteredHousing.isNotEmpty) ...[
          Row(
            children: [
              const Icon(Icons.house_rounded, color: Colors.blue, size: 20),
              const SizedBox(width: 8),
              Text('Housing Listings (${filteredHousing.length})', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            ],
          ),
          const SizedBox(height: 12),
          ...filteredHousing.map((h) {
            return GestureDetector(
              onTap: () => context.push('/listing/${h.id}', extra: h),
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
                ),
                child: Row(
                  children: [
                    PlazaImage(
                      imageUrl: h.photos.isNotEmpty ? h.photos.first : null,
                      width: 72,
                      height: 72,
                      borderRadius: BorderRadius.circular(14),
                      category: PlazaImageCategory.housing,
                      fallbackLabel: h.title,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            h.title,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            h.address ?? 'FULAFIA Environs',
                            style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                            maxLines: 1,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            PlazaCurrency.format(h.rentAmount, period: h.rentPeriod),
                            style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.w900, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 20),
        ],

        // Marketplace Matches
        if (filteredMarketplace.isNotEmpty) ...[
          Row(
            children: [
              const Icon(Icons.shopping_bag_rounded, color: Colors.orange, size: 20),
              const SizedBox(width: 8),
              Text('Marketplace Items (${filteredMarketplace.length})', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            ],
          ),
          const SizedBox(height: 12),
          ...filteredMarketplace.map((m) {
            return GestureDetector(
              onTap: () => context.push('/marketplace/${m.id}', extra: m),
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
                ),
                child: Row(
                  children: [
                    PlazaImage(
                      imageUrl: m.photos.isNotEmpty ? m.photos.first : null,
                      width: 72,
                      height: 72,
                      borderRadius: BorderRadius.circular(14),
                      category: PlazaImageCategory.marketplace,
                      fallbackLabel: m.title,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.title,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            m.condition.replaceAll('_', ' ').toUpperCase(),
                            style: TextStyle(color: Colors.grey.shade500, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            PlazaCurrency.format(m.price),
                            style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.w900, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 20),
        ],

        // Food Matches
        if (filteredFood.isNotEmpty) ...[
          Row(
            children: [
              const Icon(Icons.restaurant_rounded, color: Colors.deepOrange, size: 20),
              const SizedBox(width: 8),
              Text('Campus Bites & Food (${filteredFood.length})', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            ],
          ),
          const SizedBox(height: 12),
          ...filteredFood.map((f) {
            return GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                if (f.kitchenId.isNotEmpty) {
                  context.push('/food/${f.kitchenId}');
                } else {
                  context.push('/food');
                }
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
                ),
                child: Row(
                  children: [
                    PlazaImage(
                      imageUrl: f.photoUrl.isNotEmpty ? f.photoUrl : null,
                      width: 72,
                      height: 72,
                      borderRadius: BorderRadius.circular(14),
                      category: PlazaImageCategory.food,
                      fallbackLabel: f.name,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            f.name,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${f.kitchenName} • ⏱ ${f.prepTime}',
                            style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                            maxLines: 1,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            PlazaCurrency.format(f.price),
                            style: const TextStyle(color: Colors.deepOrange, fontWeight: FontWeight.w900, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 20),
        ],

        // Academic Matches
        if (filteredAcademics.isNotEmpty) ...[
          Row(
            children: [
              const Icon(Icons.school_rounded, color: Colors.teal, size: 20),
              const SizedBox(width: 8),
              Text('Study Vault & Past Questions (${filteredAcademics.length})', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            ],
          ),
          const SizedBox(height: 12),
          ...filteredAcademics.map((a) {
            return GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                context.push('/academics/${a.id}', extra: a);
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: Colors.teal.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.teal.withValues(alpha: 0.2)),
                      ),
                      child: const Center(
                        child: Icon(Icons.menu_book_rounded, color: Colors.teal, size: 30),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            a.courseCode,
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${a.courseTitle} • ${a.department}',
                            style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.teal.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  a.materialType.displayName,
                                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.teal),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${a.fileSize} • 👍 ${a.upvoteCount}',
                                style: TextStyle(color: plaza.textSecondary, fontSize: 11),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 20),
        ],

        // Roommate Matches
        if (filteredRoommates.isNotEmpty) ...[
          Row(
            children: [
              const Icon(Icons.people_alt_rounded, color: Colors.indigo, size: 20),
              const SizedBox(width: 8),
              Text('Roommate Requests (${filteredRoommates.length})', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            ],
          ),
          const SizedBox(height: 12),
          ...filteredRoommates.map((r) {
            return GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                context.push('/roommate/${r.id}', extra: r);
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
                ),
                child: Row(
                  children: [
                    PlazaImage(
                      imageUrl: (r.photos.isNotEmpty ? r.photos.first : r.userAvatar),
                      width: 72,
                      height: 72,
                      borderRadius: BorderRadius.circular(14),
                      category: PlazaImageCategory.avatar,
                      fallbackLabel: r.userName,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  r.userName,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (r.isVerified) ...[
                                const SizedBox(width: 4),
                                const Icon(Icons.verified_rounded, size: 14, color: Colors.blue),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${r.roomType} • ${r.preferredLocation}',
                            style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Budget: ${PlazaCurrency.format(r.budgetMax)}/yr',
                            style: const TextStyle(color: Colors.indigo, fontWeight: FontWeight.w900, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: Colors.grey),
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
