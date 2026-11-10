import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/utils/currency_helper.dart';
import 'package:plaza/shared/widgets/plaza_empty_state.dart';
import 'package:plaza/shared/widgets/plaza_image.dart';
import 'package:plaza/shared/widgets/universal_share_sheet.dart';
import '../../../core/constants/app_constants.dart';
import '../models/food_model.dart';
import '../providers/food_provider.dart';
import '../widgets/food_card.dart';
import '../widgets/food_customizer_dialog.dart';

class KitchenDetailScreen extends ConsumerWidget {
  final KitchenChef chef;

  const KitchenDetailScreen({super.key, required this.chef});

  Future<void> _contactChefOnWhatsApp(BuildContext context) async {
    final text = Uri.encodeComponent(
      'Hello ${chef.name}, I am contacting you from the Plaza App about your kitchen menu! 🍱',
    );
    String cleaned = chef.whatsappNumber.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleaned.startsWith('0')) cleaned = '234${cleaned.substring(1)}';
    if (cleaned.isEmpty || cleaned == '234000000000' || cleaned == '2348012345678') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chef WhatsApp number is not yet available.')),
      );
      return;
    }
    final uri = Uri.parse('https://wa.me/$cleaned?text=$text');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.of(context).size.width;
    final itemsAsync = ref.watch(kitchenItemsProvider(chef.id));
    final cartCount = ref.watch(foodCartTotalItemsProvider);
    final cartSubtotal = ref.watch(foodCartSubtotalProvider);

    return Scaffold(
      backgroundColor: plaza.bg,
      body: CustomScrollView(
        slivers: [
          // ── Kitchen Header App Bar ──
          SliverAppBar(
            expandedHeight: 220,
            pinned: true,
            backgroundColor: plaza.bg,
            leading: IconButton(
              icon: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.arrow_back_ios_new_rounded, size: 16, color: Colors.white),
              ),
              onPressed: () => context.canPop() ? context.pop() : context.go('/food'),
            ),
            actions: [
              IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.5),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.share_rounded, size: 18, color: Colors.white),
                ),
                onPressed: () {
                  UniversalShareSheet.show(
                    context,
                    title: chef.name,
                    subtitle: '${chef.specialty} • ${chef.lodgeName}',
                    categoryLabel: 'Campus Kitchen',
                    categoryColor: Colors.orange,
                    imageUrl: chef.avatarUrl,
                    deepLink: '${AppConstants.webAppUrl}/food/${chef.id}',
                    shareText: 'Order delicious food from "${chef.name}" on Plaza! Menu & Fast Delivery: ${AppConstants.webAppUrl}/food/${chef.id}',
                  );
                },
                tooltip: 'Share Kitchen',
              ),
              IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.5),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.chat_bubble_outline_rounded, size: 18, color: Colors.white),
                ),
                onPressed: () => _contactChefOnWhatsApp(context),
                tooltip: 'WhatsApp Chef',
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  PlazaImage(
                    imageUrl: chef.avatarUrl,
                    fit: BoxFit.cover,
                    category: PlazaImageCategory.food,
                  ),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.3),
                          Colors.black.withValues(alpha: 0.8),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 20,
                    left: 20,
                    right: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              chef.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 22,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.green,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'Open Now',
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 10),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${chef.specialty} • ${chef.lodgeName}',
                          style: const TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(Icons.star_rounded, color: Colors.amber, size: 16),
                            const SizedBox(width: 4),
                            Text(
                              chef.reviewsCount > 0
                                  ? '${chef.rating.toStringAsFixed(1)} (${chef.reviewsCount} reviews)'
                                  : 'New Campus Kitchen',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                            const SizedBox(width: 14),
                            const Icon(Icons.delivery_dining_rounded, color: Colors.white70, size: 16),
                            const SizedBox(width: 4),
                            Text(
                              '${chef.deliveryTime} (${PlazaCurrency.format(chef.deliveryFee)})',
                              style: const TextStyle(color: Colors.white70, fontSize: 12),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Bio Section ──
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
                ),
                child: Text(
                  chef.bio,
                  style: TextStyle(color: plaza.textSecondary, fontSize: 13, height: 1.3),
                ),
              ),
            ),
          ),

          // ── Menu Header ──
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Text(
                'Kitchen Menu',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: plaza.accent),
              ),
            ),
          ),

          // ── Menu Dishes Grid ──
          itemsAsync.when(
            data: (items) {
              if (items.isEmpty) {
                return const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20, vertical: 32),
                    child: PlazaEmptyState(
                      icon: Icons.restaurant_menu_rounded,
                      title: 'No Dishes Available',
                      subtitle: 'This campus kitchen currently has no active dishes listed.',
                    ),
                  ),
                );
              }

              return SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: screenWidth > 900 ? 4 : (screenWidth > 600 ? 3 : 2),
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    childAspectRatio: screenWidth > 900 ? 0.76 : (screenWidth > 600 ? 0.74 : 0.70),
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
            loading: () => const SliverToBoxAdapter(
              child: Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator())),
            ),
            error: (e, _) => SliverToBoxAdapter(
              child: Center(child: Text('Error loading menu: $e')),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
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
}
