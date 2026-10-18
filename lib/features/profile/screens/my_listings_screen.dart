import 'package:flutter/material.dart';
import '../../../core/utils/cloudinary_url_helper.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/theme/app_theme.dart';
import '../../housing/models/housing_listing.dart';
import '../../housing/providers/housing_provider.dart';
import '../../housing/repositories/housing_repository.dart';
import '../../marketplace/models/marketplace_listing.dart';
import '../../marketplace/providers/marketplace_provider.dart';
import '../../marketplace/repositories/marketplace_repository.dart';
import '../../monetization/widgets/boost_listing_bottom_sheet.dart';

final myHousingProvider = FutureProvider.autoDispose<List<HousingListing>>((ref) async {
  final userId = Supabase.instance.client.auth.currentUser?.id;
  if (userId == null) return [];
  final res = await Supabase.instance.client
      .from('listings')
      .select()
      .eq('owner_id', userId)
      .order('created_at', ascending: false);
  return (res as List).map((e) => HousingListing.fromJson(e)).toList();
});

final myMarketplaceProvider = FutureProvider.autoDispose<List<MarketplaceListing>>((ref) async {
  final userId = Supabase.instance.client.auth.currentUser?.id;
  if (userId == null) return [];
  final res = await Supabase.instance.client
      .from('marketplace_listings')
      .select()
      .eq('seller_id', userId)
      .order('created_at', ascending: false);
  return (res as List).map((e) => MarketplaceListing.fromJson(e)).toList();
});

class MyListingsScreen extends ConsumerWidget {
  const MyListingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plaza = context.plaza;
    final housingAsync = ref.watch(myHousingProvider);
    final marketplaceAsync = ref.watch(myMarketplaceProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: plaza.bg,
        appBar: AppBar(
          title: const Text('My Listings & Properties',
              style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: -0.3)),
          backgroundColor: plaza.bg,
          elevation: 0,
          leading: context.canPop()
              ? IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                  onPressed: () => context.pop(),
                )
              : null,
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Housing & Hostels'),
              Tab(text: 'Marketplace Items'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildHousingTab(context, ref, housingAsync),
            _buildMarketplaceTab(context, ref, marketplaceAsync),
          ],
        ),
      ),
    );
  }

  Widget _buildHousingTab(
      BuildContext context, WidgetRef ref, AsyncValue<List<HousingListing>> state) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    return state.when(
      data: (listings) {
        if (listings.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.house_outlined, size: 56, color: plaza.textSecondary),
                const SizedBox(height: 12),
                Text('No housing properties posted yet.',
                    style: TextStyle(color: plaza.textSecondary, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => context.push('/create-listing'),
                  icon: const Icon(Icons.add_home_rounded),
                  label: const Text('Post Accommodation'),
                ),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => ref.refresh(myHousingProvider),
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: listings.length,
            itemBuilder: (context, index) {
              final listing = listings[index];
              final isRented = listing.status == 'rented';

              return Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 76,
                        height: 76,
                        color: isDark ? Colors.grey.shade900 : Colors.grey.shade200,
                        child: listing.photos.isNotEmpty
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
                            : const Icon(Icons.house_rounded, color: Colors.grey),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: isRented
                                      ? Colors.teal.withValues(alpha: 0.15)
                                      : Colors.green.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  isRented ? 'RENTED' : 'ACTIVE',
                                  style: TextStyle(
                                    color: isRented ? Colors.teal : Colors.green,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                              if (listing.isFeatured) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: plaza.accent.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.bolt_rounded, size: 12, color: plaza.accent),
                                      const SizedBox(width: 2),
                                      Text(
                                        'BOOSTED',
                                        style: TextStyle(
                                          color: plaza.accent,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 9,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            listing.title,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${currencyFormatter.format(listing.rentAmount)} / ${listing.rentPeriod}',
                            style: TextStyle(
                                color: plaza.accent, fontWeight: FontWeight.w900, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert_rounded),
                      onSelected: (action) =>
                          _handleHousingAction(context, ref, listing, action),
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          value: 'boost',
                          child: Row(
                            children: [
                              Icon(Icons.bolt_rounded, size: 18, color: plaza.accent),
                              const SizedBox(width: 10),
                              Text('Boost Listing',
                                  style: TextStyle(color: plaza.accent, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'view',
                          child: const Row(
                            children: [
                              Icon(Icons.visibility_outlined, size: 18),
                              SizedBox(width: 10),
                              Text('View Details'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'toggle_status',
                          child: Row(
                            children: [
                              Icon(
                                  isRented
                                      ? Icons.check_circle_outline_rounded
                                      : Icons.handshake_outlined,
                                  size: 18,
                                  color: isRented ? Colors.green : Colors.teal),
                              const SizedBox(width: 10),
                              Text(isRented ? 'Mark as Available' : 'Mark as Rented'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'edit',
                          child: const Row(
                            children: [
                              Icon(Icons.edit_outlined, size: 18),
                              SizedBox(width: 10),
                              Text('Edit Rent/Title'),
                            ],
                          ),
                        ),
                        const PopupMenuDivider(),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline_rounded, size: 18, color: Colors.red),
                              SizedBox(width: 10),
                              Text('Delete Listing', style: TextStyle(color: Colors.red)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }

  Widget _buildMarketplaceTab(
      BuildContext context, WidgetRef ref, AsyncValue<List<MarketplaceListing>> state) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    return state.when(
      data: (listings) {
        if (listings.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.shopping_bag_outlined, size: 56, color: plaza.textSecondary),
                const SizedBox(height: 12),
                Text('No items listed for sale yet.',
                    style: TextStyle(color: plaza.textSecondary, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => context.push('/create-marketplace-listing'),
                  icon: const Icon(Icons.add_shopping_cart_rounded),
                  label: const Text('Sell an Item'),
                ),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => ref.refresh(myMarketplaceProvider),
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: listings.length,
            itemBuilder: (context, index) {
              final listing = listings[index];
              final isSold = listing.status == 'sold';

              return Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 76,
                        height: 76,
                        color: isDark ? Colors.grey.shade900 : Colors.grey.shade200,
                        child: listing.photos.isNotEmpty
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
                            : const Icon(Icons.shopping_bag_rounded, color: Colors.grey),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: isSold
                                      ? Colors.red.withValues(alpha: 0.15)
                                      : Colors.green.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  isSold ? 'SOLD' : 'ACTIVE',
                                  style: TextStyle(
                                    color: isSold ? Colors.red : Colors.green,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                              if (listing.isFeatured) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: plaza.accent.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.bolt_rounded, size: 12, color: plaza.accent),
                                      const SizedBox(width: 2),
                                      Text(
                                        'BOOSTED',
                                        style: TextStyle(
                                          color: plaza.accent,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 9,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            listing.title,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            currencyFormatter.format(listing.price),
                            style: TextStyle(
                                color: Colors.orange.shade600,
                                fontWeight: FontWeight.w900,
                                fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert_rounded),
                      onSelected: (action) =>
                          _handleMarketplaceAction(context, ref, listing, action),
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          value: 'boost',
                          child: Row(
                            children: [
                              Icon(Icons.bolt_rounded, size: 18, color: plaza.accent),
                              const SizedBox(width: 10),
                              Text('Boost Listing',
                                  style: TextStyle(color: plaza.accent, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'view',
                          child: const Row(
                            children: [
                              Icon(Icons.visibility_outlined, size: 18),
                              SizedBox(width: 10),
                              Text('View Item'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'toggle_status',
                          child: Row(
                            children: [
                              Icon(
                                  isSold
                                      ? Icons.check_circle_outline_rounded
                                      : Icons.monetization_on_outlined,
                                  size: 18,
                                  color: isSold ? Colors.green : Colors.red),
                              const SizedBox(width: 10),
                              Text(isSold ? 'Mark as Active' : 'Mark as Sold'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'edit',
                          child: const Row(
                            children: [
                              Icon(Icons.edit_outlined, size: 18),
                              SizedBox(width: 10),
                              Text('Edit Price/Title'),
                            ],
                          ),
                        ),
                        const PopupMenuDivider(),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline_rounded, size: 18, color: Colors.red),
                              SizedBox(width: 10),
                              Text('Delete Listing', style: TextStyle(color: Colors.red)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }

  void _handleHousingAction(
      BuildContext context, WidgetRef ref, HousingListing listing, String action) async {
    final housingRepo = ref.read(housingRepositoryProvider);

    if (action == 'boost') {
      BoostListingBottomSheet.show(
        context,
        listingId: listing.id,
        listingTitle: listing.title,
        listingType: 'housing',
        photoUrl: listing.photos.isNotEmpty ? listing.photos.first : null,
        currentPrice: listing.rentAmount,
      );
    } else if (action == 'view') {
      context.push('/listing/${listing.id}', extra: listing);
    } else if (action == 'toggle_status') {
      final newStatus = listing.status == 'rented' ? 'active' : 'rented';
      HapticFeedback.mediumImpact();
      await housingRepo.updateListingStatus(listing.id, newStatus);
      ref.invalidate(myHousingProvider);
      ref.invalidate(listingsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(newStatus == 'rented' ? 'Marked as Rented 🏡' : 'Marked as Available ✅'),
          behavior: SnackBarBehavior.floating,
        ));
      }
    } else if (action == 'edit') {
      _showEditHousingDialog(context, ref, listing);
    } else if (action == 'delete') {
      _showDeleteConfirmation(
        context,
        title: 'Delete Housing Listing',
        message: 'Are you sure you want to delete "${listing.title}"? This cannot be undone.',
        onConfirm: () async {
          await housingRepo.deleteListing(listing.id);
          ref.invalidate(myHousingProvider);
          ref.invalidate(listingsProvider);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Housing listing deleted.'),
              behavior: SnackBarBehavior.floating,
            ));
          }
        },
      );
    }
  }

  void _handleMarketplaceAction(
      BuildContext context, WidgetRef ref, MarketplaceListing listing, String action) async {
    final marketRepo = ref.read(marketplaceRepositoryProvider);

    if (action == 'boost') {
      BoostListingBottomSheet.show(
        context,
        listingId: listing.id,
        listingTitle: listing.title,
        listingType: 'marketplace',
        photoUrl: listing.photos.isNotEmpty ? listing.photos.first : null,
        currentPrice: listing.price,
      );
    } else if (action == 'view') {
      context.push('/marketplace/${listing.id}', extra: listing);
    } else if (action == 'toggle_status') {
      final newStatus = listing.status == 'sold' ? 'active' : 'sold';
      HapticFeedback.mediumImpact();
      await marketRepo.updateListingStatus(listing.id, newStatus);
      ref.invalidate(myMarketplaceProvider);
      ref.invalidate(marketplaceListingsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(newStatus == 'sold' ? 'Marked as Sold 🛍️' : 'Marked as Active ✅'),
          behavior: SnackBarBehavior.floating,
        ));
      }
    } else if (action == 'edit') {
      _showEditMarketplaceDialog(context, ref, listing);
    } else if (action == 'delete') {
      _showDeleteConfirmation(
        context,
        title: 'Delete Marketplace Item',
        message: 'Are you sure you want to delete "${listing.title}"? This cannot be undone.',
        onConfirm: () async {
          await marketRepo.deleteListing(listing.id);
          ref.invalidate(myMarketplaceProvider);
          ref.invalidate(marketplaceListingsProvider);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Item deleted from marketplace.'),
              behavior: SnackBarBehavior.floating,
            ));
          }
        },
      );
    }
  }

  void _showEditHousingDialog(
      BuildContext context, WidgetRef ref, HousingListing listing) {
    final titleController = TextEditingController(text: listing.title);
    final rentController = TextEditingController(text: listing.rentAmount.toString());
    final descController = TextEditingController(text: listing.description ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Accommodation'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: rentController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Rent Amount (₦)', prefixText: '₦'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descController,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final newRent = int.tryParse(rentController.text.trim()) ?? listing.rentAmount;
              final newTitle = titleController.text.trim();
              if (newTitle.isEmpty) return;

              await ref.read(housingRepositoryProvider).updateListing(listing.id, {
                'title': newTitle,
                'rent_amount': newRent,
                'description': descController.text.trim(),
              });

              ref.invalidate(myHousingProvider);
              ref.invalidate(listingsProvider);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save Changes'),
          ),
        ],
      ),
    );
  }

  void _showEditMarketplaceDialog(
      BuildContext context, WidgetRef ref, MarketplaceListing listing) {
    final titleController = TextEditingController(text: listing.title);
    final priceController = TextEditingController(text: listing.price.toString());
    final descController = TextEditingController(text: listing.description ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Marketplace Item'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: priceController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Price (₦)', prefixText: '₦'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descController,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final newPrice = int.tryParse(priceController.text.trim()) ?? listing.price;
              final newTitle = titleController.text.trim();
              if (newTitle.isEmpty) return;

              await ref.read(marketplaceRepositoryProvider).updateListing(listing.id, {
                'title': newTitle,
                'price': newPrice,
                'description': descController.text.trim(),
              });

              ref.invalidate(myMarketplaceProvider);
              ref.invalidate(marketplaceListingsProvider);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save Changes'),
          ),
        ],
      ),
    );
  }

  void _showDeleteConfirmation(BuildContext context,
      {required String title, required String message, required VoidCallback onConfirm}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () {
              Navigator.pop(ctx);
              onConfirm();
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}
