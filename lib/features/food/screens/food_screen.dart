import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/utils/currency_helper.dart';
import 'package:plaza/shared/widgets/plaza_empty_state.dart';
import 'package:plaza/shared/widgets/plaza_skeleton.dart';
import '../models/food_model.dart';
import '../providers/food_provider.dart';
import '../widgets/food_card.dart';
import '../widgets/kitchen_card.dart';
import '../widgets/food_customizer_dialog.dart';

class FoodScreen extends ConsumerStatefulWidget {
  const FoodScreen({super.key});

  @override
  ConsumerState<FoodScreen> createState() => _FoodScreenState();
}

class _FoodScreenState extends ConsumerState<FoodScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final selectedCategory = ref.watch(foodCategoryFilterProvider);
    final chefsAsync = ref.watch(chefsFeedProvider);
    final foodAsync = ref.watch(foodFeedProvider);
    final cartCount = ref.watch(foodCartTotalItemsProvider);
    final cartSubtotal = ref.watch(foodCartSubtotalProvider);

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.canPop() ? context.pop() : context.go('/explore'),
        ),
        title: const Text(
          'Campus Food & Kitchens',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
        actions: [
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.shopping_bag_outlined),
                onPressed: () => context.push('/food-cart'),
                tooltip: 'Cart',
              ),
              if (cartCount > 0)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.redAccent,
                      shape: BoxShape.circle,
                    ),
                    constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                    child: Text(
                      '$cartCount',
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(chefsFeedProvider);
          ref.invalidate(foodFeedProvider);
        },
        child: CustomScrollView(
          slivers: [
            // ── Search & Filter Bar ──
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 4, AppSpacing.lg, 12),
              child: TextField(
                controller: _searchController,
                onChanged: (val) => ref.read(foodSearchQueryProvider.notifier).state = val.trim(),
                decoration: InputDecoration(
                  hintText: 'Search jollof rice, shawarma, soups, pastries...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            ref.read(foodSearchQueryProvider.notifier).state = '';
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: plaza.borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: plaza.borderColor),
                  ),
                ),
              ),
            ),
          ),

          // ── Category Filter Pills ──
          SliverToBoxAdapter(
            child: SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                children: [
                  _buildCategoryChip(
                    label: 'All Meals',
                    isSelected: selectedCategory == null,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(foodCategoryFilterProvider.notifier).state = null;
                    },
                    plaza: plaza,
                    isDark: isDark,
                  ),
                  const SizedBox(width: 8),
                  ...FoodCategory.values.map((cat) {
                    final isSelected = selectedCategory == cat;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _buildCategoryChip(
                        label: cat.displayName,
                        isSelected: isSelected,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          ref.read(foodCategoryFilterProvider.notifier).state = isSelected ? null : cat;
                        },
                        plaza: plaza,
                        isDark: isDark,
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 18)),

          // ── Featured Student Kitchens Carousel ──
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Row(
                children: [
                  const Text(
                    'Campus Kitchens',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                  ),
                  const Spacer(),
                  Text(
                    'Lodge Delivery',
                    style: TextStyle(fontSize: 12, color: plaza.textSecondary, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 12)),

          SliverToBoxAdapter(
            child: SizedBox(
              height: 180,
              child: chefsAsync.when(
                data: (chefs) => ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                  itemCount: chefs.length,
                  separatorBuilder: (context, index) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final chef = chefs[index];
                    return KitchenCard(
                      chef: chef,
                      onTap: () => context.push('/kitchen/${chef.id}', extra: chef),
                    );
                  },
                ),
                loading: () => ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                  itemCount: 3,
                  separatorBuilder: (context, index) => const SizedBox(width: 12),
                  itemBuilder: (context, index) => const SizedBox(
                    width: 220,
                    child: PlazaSkeletonCard(),
                  ),
                ),
                error: (e, _) => Center(child: Text('Error: $e')),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),

          // ── Trending Campus Meals Grid ──
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Row(
                children: [
                  const Text(
                    'Popular Dishes & Snacks',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                  ),
                  const Spacer(),
                  foodAsync.maybeWhen(
                    data: (items) => Text(
                      '${items.length} items',
                      style: TextStyle(fontSize: 12, color: plaza.textSecondary, fontWeight: FontWeight.bold),
                    ),
                    orElse: () => const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 12)),

          foodAsync.when(
            data: (items) {
              if (items.isEmpty) {
                return const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                    child: PlazaEmptyState(
                      icon: Icons.restaurant_menu_rounded,
                      title: 'No Meals Found',
                      subtitle: 'No campus meals currently match this category or search term.',
                    ),
                  ),
                );
              }

              final screenWidth = MediaQuery.of(context).size.width;
              final foodCrossAxisCount = screenWidth > 900 ? 4 : (screenWidth > 600 ? 3 : 2);

              return SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: foodCrossAxisCount,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    childAspectRatio: 0.76,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final item = items[index];
                      return FoodCard(
                        item: item,
                        onTap: () => FoodCustomizerDialog.show(context, item),
                        onAddToCart: () => FoodCustomizerDialog.show(context, item),
                      );
                    },
                    childCount: items.length,
                  ),
                ),
              );
            },
            loading: () {
              final screenWidth = MediaQuery.of(context).size.width;
              final foodCrossAxisCount = screenWidth > 900 ? 4 : (screenWidth > 600 ? 3 : 2);

              return SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: foodCrossAxisCount,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    childAspectRatio: 0.76,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => const PlazaSkeletonCard(),
                    childCount: 4,
                  ),
                ),
              );
            },
            error: (e, _) => SliverToBoxAdapter(
              child: Center(child: Text('Error loading meals: $e')),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ),
    ),

      // ── Floating Cart Bar ──
      bottomNavigationBar: cartCount > 0
          ? Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: plaza.surfaceColor,
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 16, offset: const Offset(0, -4)),
                ],
              ),
              child: SafeArea(
                top: false,
                child: ElevatedButton(
                  onPressed: () => context.push('/food-cart'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: plaza.accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$cartCount items',
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                        ),
                      ),
                      const Row(
                        children: [
                          Icon(Icons.shopping_bag_outlined, size: 18),
                          SizedBox(width: 6),
                          Text(
                            'View Cart',
                            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                          ),
                        ],
                      ),
                      Text(
                        PlazaCurrency.format(cartSubtotal),
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildCategoryChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    required PlazaThemeExtension plaza,
    required bool isDark,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? plaza.accent
              : (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.04)),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? plaza.accent : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.08)),
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
              fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }
}
