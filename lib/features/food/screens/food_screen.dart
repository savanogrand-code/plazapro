import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_shadows.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/utils/currency_helper.dart';
import 'package:plaza/shared/widgets/campus_empty_state.dart';
import 'package:plaza/shared/widgets/campus_skeleton.dart';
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final selectedCategory = ref.watch(foodCategoryFilterProvider);
    final chefsAsync = ref.watch(chefsFeedProvider);
    final foodAsync = ref.watch(foodFeedProvider);
    final cartCount = ref.watch(foodCartTotalItemsProvider);
    final cartSubtotal = ref.watch(foodCartSubtotalProvider);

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
          onPressed: () => context.canPop() ? context.pop() : context.go('/explore'),
        ),
        title: Text(
          'Campus Food & Kitchens',
          style: CampusTextStyles.displayMD(color: textPrimary),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.storefront_outlined, color: textPrimary),
            onPressed: () => context.push('/my-kitchen'),
            tooltip: 'My kitchen',
          ),
          Stack(
            children: [
              IconButton(
                icon: Icon(Icons.shopping_bag_outlined, color: textPrimary),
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
                      color: CampusColors.amber,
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
          const SizedBox(width: CampusSpacing.xs),
        ],
      ),
      body: RefreshIndicator(
        color: CampusColors.amber,
        onRefresh: () async {
          ref.invalidate(chefsFeedProvider);
          ref.invalidate(foodFeedProvider);
        },
        child: CustomScrollView(
          slivers: [
            // ── Search Bar ──
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, 4, CampusSpacing.lg, CampusSpacing.sm),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md),
                  decoration: BoxDecoration(
                    color: isDark ? CampusColors.surfaceDark : CampusColors.surface,
                    borderRadius: BorderRadius.circular(CampusRadius.lg),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.search_rounded, size: 20, color: textSecondary),
                      const SizedBox(width: CampusSpacing.sm),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          onChanged: (val) => ref.read(foodSearchQueryProvider.notifier).state = val.trim(),
                          style: CampusTextStyles.bodyMD(color: textPrimary),
                          decoration: InputDecoration(
                            hintText: 'Search jollof rice, shawarma, soups, pastries...',
                            hintStyle: CampusTextStyles.bodyMD(color: textSecondary),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: CampusSpacing.md),
                          ),
                        ),
                      ),
                      if (_searchController.text.isNotEmpty)
                        GestureDetector(
                          onTap: () {
                            _searchController.clear();
                            ref.read(foodSearchQueryProvider.notifier).state = '';
                          },
                          child: Icon(Icons.close_rounded, size: 18, color: textSecondary),
                        ),
                    ],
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
                  padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg),
                  children: [
                    _buildCategoryChip(
                      label: 'All Meals',
                      isSelected: selectedCategory == null,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref.read(foodCategoryFilterProvider.notifier).state = null;
                      },
                      isDark: isDark,
                    ),
                    const SizedBox(width: CampusSpacing.sm),
                    ...FoodCategory.values.map((cat) {
                      final isSelected = selectedCategory == cat;
                      return Padding(
                        padding: const EdgeInsets.only(right: CampusSpacing.sm),
                        child: _buildCategoryChip(
                          label: cat.displayName,
                          isSelected: isSelected,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            ref.read(foodCategoryFilterProvider.notifier).state = isSelected ? null : cat;
                          },
                          isDark: isDark,
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: CampusSpacing.lg)),

            // ── Featured Student Kitchens Carousel ──
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg),
                child: Row(
                  children: [
                    Text(
                      'Campus Kitchens',
                      style: CampusTextStyles.headingMD(color: textPrimary),
                    ),
                    const Spacer(),
                    Text(
                      'Lodge Delivery',
                      style: CampusTextStyles.labelSM(color: textSecondary),
                    ),
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: CampusSpacing.md)),

            SliverToBoxAdapter(
              child: SizedBox(
                height: 180,
                child: chefsAsync.when(
                  data: (chefs) => ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg),
                    itemCount: chefs.length,
                    separatorBuilder: (context, index) => const SizedBox(width: CampusSpacing.md),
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
                    padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg),
                    itemCount: 3,
                    separatorBuilder: (context, index) => const SizedBox(width: CampusSpacing.md),
                    itemBuilder: (context, index) => const SizedBox(
                      width: 170,
                      child: CampusSkeleton(height: 180, borderRadius: CampusRadius.xl),
                    ),
                  ),
                  error: (e, _) => Center(child: Text('Error: $e')),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: CampusSpacing.xxl)),

            // ── Trending Campus Meals Grid ──
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg),
                child: Row(
                  children: [
                    Text(
                      'Popular Dishes & Snacks',
                      style: CampusTextStyles.headingMD(color: textPrimary),
                    ),
                    const Spacer(),
                    foodAsync.maybeWhen(
                      data: (items) => Text(
                        '${items.length} items',
                        style: CampusTextStyles.labelSM(color: textSecondary),
                      ),
                      orElse: () => const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: CampusSpacing.md)),

            foodAsync.when(
              data: (items) {
                if (items.isEmpty) {
                  return const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                      child: CampusEmptyState(
                        icon: Icons.restaurant_menu_rounded,
                        title: 'No Meals Found',
                        body: 'No campus meals currently match this category or search term.',
                      ),
                    ),
                  );
                }

                final screenWidth = MediaQuery.of(context).size.width;
                final foodCrossAxisCount = screenWidth > 900 ? 4 : (screenWidth > 600 ? 3 : 2);
                final foodChildAspectRatio = screenWidth > 900 ? 0.76 : (screenWidth > 600 ? 0.74 : 0.70);

                return SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: foodCrossAxisCount,
                      mainAxisSpacing: CampusSpacing.md,
                      crossAxisSpacing: CampusSpacing.md,
                      childAspectRatio: foodChildAspectRatio,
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
                final foodChildAspectRatio = screenWidth > 900 ? 0.76 : (screenWidth > 600 ? 0.74 : 0.70);

                return SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: foodCrossAxisCount,
                      mainAxisSpacing: CampusSpacing.md,
                      crossAxisSpacing: CampusSpacing.md,
                      childAspectRatio: foodChildAspectRatio,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => const CampusSkeleton(height: 200, borderRadius: CampusRadius.lg),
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
              padding: const EdgeInsets.all(CampusSpacing.lg),
              decoration: BoxDecoration(
                color: isDark ? CampusColors.surfaceDark : CampusColors.surface,
                boxShadow: isDark ? CampusShadows.none : CampusShadows.sheet,
              ),
              child: SafeArea(
                top: false,
                child: ElevatedButton(
                  onPressed: () => context.push('/food-cart'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: CampusColors.amber,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.lg)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(CampusRadius.sm),
                        ),
                        child: Text(
                          '$cartCount items',
                          style: CampusTextStyles.labelMD(color: Colors.white),
                        ),
                      ),
                      Row(
                        children: [
                          const Icon(Icons.shopping_bag_outlined, size: 18),
                          const SizedBox(width: 6),
                          Text(
                            'View Cart',
                            style: CampusTextStyles.buttonMD(color: Colors.white),
                          ),
                        ],
                      ),
                      Text(
                        PlazaCurrency.format(cartSubtotal),
                        style: CampusTextStyles.price(color: Colors.white),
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
    required bool isDark,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(CampusRadius.full),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md, vertical: CampusSpacing.xs + 2),
        decoration: BoxDecoration(
          color: isSelected
              ? CampusColors.amber
              : (isDark ? CampusColors.surfaceDark : CampusColors.surface),
          borderRadius: BorderRadius.circular(CampusRadius.full),
          border: Border.all(
            color: isSelected
                ? CampusColors.amber
                : (isDark ? CampusColors.borderDark : CampusColors.border),
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: CampusTextStyles.labelMD(
              color: isSelected
                  ? Colors.white
                  : (isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary),
            ),
          ),
        ),
      ),
    );
  }
}
