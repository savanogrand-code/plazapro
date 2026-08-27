import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import '../../../core/utils/cloudinary_url_helper.dart';
import '../providers/admin_food_provider.dart';

class AdminFoodScreen extends ConsumerWidget {
  const AdminFoodScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final chefsAsync = ref.watch(adminChefsListProvider);

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        title: const Text('Campus Kitchens Manager', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
      ),
      body: chefsAsync.when(
        data: (chefs) {
          if (chefs.isEmpty) {
            return const Center(child: Text('No registered campus kitchens.'));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(AppSpacing.lg),
            itemCount: chefs.length,
            itemBuilder: (context, index) {
              final chef = chefs[index];

              return Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundImage: CachedNetworkImageProvider(CloudinaryUrl.avatar(chef.avatarUrl)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(chef.name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                          const SizedBox(height: 2),
                          Text(
                            '${chef.specialty} • ${chef.lodgeName}',
                            style: TextStyle(color: plaza.textSecondary, fontSize: 12),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '★ ${chef.rating.toStringAsFixed(1)} • Delivery ₦${chef.deliveryFee}',
                            style: TextStyle(color: plaza.accent, fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.restaurant_menu_rounded, size: 20),
                      tooltip: 'Inspect Menu',
                      onPressed: () => context.push('/kitchen/${chef.id}', extra: chef),
                    ),
                    IconButton(
                      icon: Icon(
                        chef.isOpenNow ? Icons.store_rounded : Icons.storefront_outlined,
                        color: chef.isOpenNow ? Colors.green : Colors.orange,
                        size: 20,
                      ),
                      tooltip: chef.isOpenNow ? 'Close Kitchen' : 'Open Kitchen',
                      onPressed: () {
                        ref.read(adminFoodControllerProvider.notifier).toggleKitchenStatus(chef.id, chef.isOpenNow);
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                      tooltip: 'Delete Kitchen',
                      onPressed: () {
                        ref.read(adminFoodControllerProvider.notifier).deleteChef(chef.id);
                      },
                    ),
                  ],
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error loading kitchens: $e')),
      ),
    );
  }
}
