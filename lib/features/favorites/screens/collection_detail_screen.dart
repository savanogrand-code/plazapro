import 'package:flutter/material.dart';
import '../../../core/utils/cloudinary_url_helper.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_spacing.dart';
import '../models/collection_model.dart';
import '../providers/favorites_provider.dart';
import '../screens/saved_screen.dart';

import '../providers/collection_provider.dart';

class CollectionDetailScreen extends ConsumerWidget {
  final SavedCollection collection;

  const CollectionDetailScreen({super.key, required this.collection});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final favoritesState = ref.watch(userFavoritesProvider);

    final colors = [Colors.blue, Colors.purple, Colors.pink, Colors.orange, Colors.teal];
    final color = colors[collection.colorIndex % colors.length];

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        title: Text(collection.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: plaza.bg,
        elevation: 0,
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (action) {
              if (action == 'rename') {
                _showRenameDialog(context, ref);
              } else if (action == 'delete') {
                _showDeleteDialog(context, ref);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'rename',
                child: Row(
                  children: [
                    Icon(Icons.edit_outlined, size: 18),
                    SizedBox(width: 10),
                    Text('Rename Folder'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline_rounded, size: 18, color: Colors.red),
                    SizedBox(width: 10),
                    Text('Delete Folder', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: favoritesState.when(
        data: (favorites) {
          final collectionItems = favorites.where((f) => f.collectionId == collection.id).toList();

          if (collectionItems.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.folder_open_rounded, size: 56, color: color),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text('This folder is empty', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Save items to "${collection.name}" when browsing.',
                    style: TextStyle(color: plaza.textSecondary),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
            itemCount: collectionItems.length,
            itemBuilder: (context, index) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ModernFavoriteCard(fav: collectionItems[index]),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Text('Error: $err', style: TextStyle(color: theme.colorScheme.error)),
        ),
      ),
    );
  }

  void _showRenameDialog(BuildContext context, WidgetRef ref) {
    final controller = TextEditingController(text: collection.name);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Folder'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Folder Name'),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final newName = controller.text.trim();
              if (newName.isNotEmpty) {
                await ref
                    .read(collectionControllerProvider.notifier)
                    .updateCollection(collection.id, newName);
                if (ctx.mounted) Navigator.pop(ctx);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showDeleteDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Folder'),
        content: Text('Are you sure you want to delete "${collection.name}"? Saved items will not be deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () async {
              await ref.read(collectionControllerProvider.notifier).deleteCollection(collection.id);
              if (ctx.mounted) {
                Navigator.pop(ctx);
                context.pop();
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}

// Reusable favorite card for collection details
class _ModernFavoriteCard extends ConsumerWidget {
  final FavoriteListing fav;

  const _ModernFavoriteCard({required this.fav});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isHousing = fav.listingType == 'housing';
    final detailState = ref.watch(favoriteDetailProvider(fav));

    return GestureDetector(
      onTap: () {
        if (isHousing) {
          context.push('/listing/${fav.listingId}');
        } else {
          context.push('/marketplace/${fav.listingId}');
        }
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.06),
          ),
        ),
        child: detailState.when(
          data: (data) {
            if (data.isEmpty) return const SizedBox.shrink();
            final title = data['title'] as String;
            final price = data['price'] as int;
            final photo = data['photo'] as String?;
            final location = data['location'] as String;
            final unit = data['unit'] as String?;

            return Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: 72,
                    height: 72,
                    color: isDark ? Colors.grey.shade900 : Colors.grey.shade200,
                    child: photo != null
                        ? CachedNetworkImage(
  imageUrl: CloudinaryUrl.detail(photo),
  memCacheWidth: 800, fit: BoxFit.cover,
  placeholder: (context, url) => Container(
    color: Colors.grey.shade200,
    child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
  ),
  errorWidget: (context, url, error) => Container(
    color: Colors.grey.shade300,
    child: const Center(child: Icon(Icons.broken_image_rounded, color: Colors.grey)),
  ),
)
                        : Icon(isHousing ? Icons.house_rounded : Icons.shopping_bag_rounded, color: Colors.grey),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(location, style: TextStyle(color: plaza.textSecondary, fontSize: 11), maxLines: 1),
                      const SizedBox(height: 4),
                      Text(
                        unit != null ? '₦$price / $unit' : '₦$price',
                        style: TextStyle(
                          color: isHousing ? Colors.blue.shade600 : Colors.orange.shade700,
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.favorite_rounded, color: Colors.redAccent, size: 20),
                  onPressed: () {
                    ref.read(toggleFavoriteControllerProvider.notifier).toggle(fav.listingId, fav.listingType, true);
                  },
                ),
              ],
            );
          },
          loading: () => const SizedBox(height: 72, child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
          error: (_, stack) => const SizedBox(height: 72, child: Center(child: Text('Item unavailable'))),
        ),
      ),
    );
  }
}
