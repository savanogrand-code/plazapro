import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/shared/widgets/campus_card.dart';
import 'package:plaza/shared/widgets/campus_empty_state.dart';
import '../../../shared/widgets/plaza_image.dart';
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    final housingAsync = ref.watch(myHousingProvider);
    final marketplaceAsync = ref.watch(myMarketplaceProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(
          title: Text(
            'My Listings & Inventory',
            style: CampusTextStyles.headingMD(color: textPrimary),
          ),
          backgroundColor: bgColor,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: textPrimary),
            onPressed: () => context.canPop() ? context.pop() : context.go('/profile'),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(48),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg, vertical: CampusSpacing.xs),
              decoration: BoxDecoration(
                color: isDark ? CampusColors.surfaceDark : CampusColors.surfaceVariant,
                borderRadius: BorderRadius.circular(CampusRadius.full),
              ),
              child: TabBar(
                indicator: BoxDecoration(
                  color: CampusColors.amber,
                  borderRadius: BorderRadius.circular(CampusRadius.full),
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                labelColor: Colors.white,
                unselectedLabelColor: textSecondary,
                labelStyle: CampusTextStyles.labelMD(color: Colors.white),
                unselectedLabelStyle: CampusTextStyles.labelMD(color: textSecondary),
                dividerColor: Colors.transparent,
                tabs: const [
                  Tab(text: 'Housing & Hostels'),
                  Tab(text: 'Marketplace Items'),
                ],
              ),
            ),
          ),
        ),
        body: TabBarView(
          children: [
            _buildHousingTab(context, ref, housingAsync, isDark),
            _buildMarketplaceTab(context, ref, marketplaceAsync, isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildHousingTab(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<HousingListing>> state,
    bool isDark,
  ) {
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    return state.when(
      data: (listings) {
        if (listings.isEmpty) {
          return CampusEmptyState(
            icon: Icons.home_work_outlined,
            title: 'No properties posted yet',
            body: 'Have a hostel room, self-contain, or shared bedspace to rent? List it for FULAFIA students.',
            ctaLabel: 'Post Accommodation',
            onCta: () => context.push('/create-listing'),
          );
        }
        return RefreshIndicator(
          color: CampusColors.amber,
          onRefresh: () async => ref.refresh(myHousingProvider),
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(
              horizontal: CampusSpacing.lg,
              vertical: CampusSpacing.md,
            ),
            itemCount: listings.length,
            itemBuilder: (context, index) {
              final listing = listings[index];
              final isRented = listing.status == 'rented';

              return CampusCard(
                margin: const EdgeInsets.only(bottom: CampusSpacing.md),
                padding: const EdgeInsets.all(CampusSpacing.md),
                child: Row(
                  children: [
                    PlazaImage(
                      imageUrl: listing.photos.isNotEmpty ? listing.photos.first : null,
                      width: 76,
                      height: 76,
                      borderRadius: BorderRadius.circular(CampusRadius.md),
                      category: PlazaImageCategory.housing,
                      fallbackLabel: listing.title,
                    ),
                    const SizedBox(width: CampusSpacing.md),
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
                                      ? CampusColors.textSecondary.withValues(alpha: 0.15)
                                      : CampusColors.success.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(CampusRadius.xs),
                                ),
                                child: Text(
                                  isRented ? 'RENTED' : 'ACTIVE',
                                  style: CampusTextStyles.labelSM(
                                    color: isRented ? textSecondary : CampusColors.success,
                                  ),
                                ),
                              ),
                              if (listing.isFeatured) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: CampusColors.amberContainer,
                                    borderRadius: BorderRadius.circular(CampusRadius.xs),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.bolt_rounded, size: 12, color: CampusColors.amber),
                                      const SizedBox(width: 2),
                                      Text(
                                        'BOOSTED',
                                        style: CampusTextStyles.labelSM(color: CampusColors.amber),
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
                            style: CampusTextStyles.headingSM(color: textPrimary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${currencyFormatter.format(listing.rentAmount)} / ${listing.rentPeriod}',
                            style: CampusTextStyles.headingSM(color: CampusColors.amber),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      icon: Icon(Icons.more_vert_rounded, color: textSecondary),
                      color: isDark ? CampusColors.surfaceDark : CampusColors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(CampusRadius.md),
                      ),
                      onSelected: (action) =>
                          _handleHousingAction(context, ref, listing, action),
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          value: 'boost',
                          child: Row(
                            children: [
                              const Icon(Icons.bolt_rounded, size: 18, color: CampusColors.amber),
                              const SizedBox(width: 10),
                              Text(
                                'Boost Listing',
                                style: CampusTextStyles.labelMD(color: CampusColors.amber),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'view',
                          child: Row(
                            children: [
                              Icon(Icons.visibility_outlined, size: 18, color: textPrimary),
                              const SizedBox(width: 10),
                              Text('View Details', style: CampusTextStyles.bodyMD(color: textPrimary)),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'toggle_status',
                          child: Row(
                            children: [
                              Icon(
                                isRented ? Icons.check_circle_outline_rounded : Icons.handshake_outlined,
                                size: 18,
                                color: isRented ? CampusColors.success : textSecondary,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                isRented ? 'Mark as Available' : 'Mark as Rented',
                                style: CampusTextStyles.bodyMD(color: textPrimary),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Icons.edit_outlined, size: 18, color: textPrimary),
                              const SizedBox(width: 10),
                              Text('Edit Rent/Title', style: CampusTextStyles.bodyMD(color: textPrimary)),
                            ],
                          ),
                        ),
                        const PopupMenuDivider(),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              const Icon(Icons.delete_outline_rounded, size: 18, color: CampusColors.error),
                              const SizedBox(width: 10),
                              Text('Delete Listing', style: CampusTextStyles.bodyMD(color: CampusColors.error)),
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
      loading: () => const Center(child: CircularProgressIndicator(color: CampusColors.amber)),
      error: (e, _) => Center(
        child: Text('Error loading housing listings: $e',
            style: CampusTextStyles.bodyMD(color: textSecondary)),
      ),
    );
  }

  Widget _buildMarketplaceTab(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<MarketplaceListing>> state,
    bool isDark,
  ) {
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    return state.when(
      data: (listings) {
        if (listings.isEmpty) {
          return CampusEmptyState(
            icon: Icons.storefront_outlined,
            title: 'No items listed for sale',
            body: 'Got textbooks, electronics, gadgets or room essentials? Sell quickly to campus coursemates.',
            ctaLabel: 'Sell an Item',
            onCta: () => context.push('/create-marketplace-listing'),
          );
        }
        return RefreshIndicator(
          color: CampusColors.amber,
          onRefresh: () async => ref.refresh(myMarketplaceProvider),
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(
              horizontal: CampusSpacing.lg,
              vertical: CampusSpacing.md,
            ),
            itemCount: listings.length,
            itemBuilder: (context, index) {
              final listing = listings[index];
              final isSold = listing.status == 'sold';

              return CampusCard(
                margin: const EdgeInsets.only(bottom: CampusSpacing.md),
                padding: const EdgeInsets.all(CampusSpacing.md),
                child: Row(
                  children: [
                    PlazaImage(
                      imageUrl: listing.photos.isNotEmpty ? listing.photos.first : null,
                      width: 76,
                      height: 76,
                      borderRadius: BorderRadius.circular(CampusRadius.md),
                      category: PlazaImageCategory.marketplace,
                      fallbackLabel: listing.title,
                    ),
                    const SizedBox(width: CampusSpacing.md),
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
                                      ? CampusColors.textSecondary.withValues(alpha: 0.15)
                                      : CampusColors.success.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(CampusRadius.xs),
                                ),
                                child: Text(
                                  isSold ? 'SOLD' : 'ACTIVE',
                                  style: CampusTextStyles.labelSM(
                                    color: isSold ? textSecondary : CampusColors.success,
                                  ),
                                ),
                              ),
                              if (listing.isFeatured) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: CampusColors.amberContainer,
                                    borderRadius: BorderRadius.circular(CampusRadius.xs),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.bolt_rounded, size: 12, color: CampusColors.amber),
                                      const SizedBox(width: 2),
                                      Text(
                                        'BOOSTED',
                                        style: CampusTextStyles.labelSM(color: CampusColors.amber),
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
                            style: CampusTextStyles.headingSM(color: textPrimary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            currencyFormatter.format(listing.price),
                            style: CampusTextStyles.headingSM(color: CampusColors.amber),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      icon: Icon(Icons.more_vert_rounded, color: textSecondary),
                      color: isDark ? CampusColors.surfaceDark : CampusColors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(CampusRadius.md),
                      ),
                      onSelected: (action) =>
                          _handleMarketplaceAction(context, ref, listing, action),
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          value: 'boost',
                          child: Row(
                            children: [
                              const Icon(Icons.bolt_rounded, size: 18, color: CampusColors.amber),
                              const SizedBox(width: 10),
                              Text(
                                'Boost Listing',
                                style: CampusTextStyles.labelMD(color: CampusColors.amber),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'view',
                          child: Row(
                            children: [
                              Icon(Icons.visibility_outlined, size: 18, color: textPrimary),
                              const SizedBox(width: 10),
                              Text('View Item', style: CampusTextStyles.bodyMD(color: textPrimary)),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'toggle_status',
                          child: Row(
                            children: [
                              Icon(
                                isSold ? Icons.check_circle_outline_rounded : Icons.monetization_on_outlined,
                                size: 18,
                                color: isSold ? CampusColors.success : CampusColors.amber,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                isSold ? 'Mark as Active' : 'Mark as Sold',
                                style: CampusTextStyles.bodyMD(color: textPrimary),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Icons.edit_outlined, size: 18, color: textPrimary),
                              const SizedBox(width: 10),
                              Text('Edit Price/Title', style: CampusTextStyles.bodyMD(color: textPrimary)),
                            ],
                          ),
                        ),
                        const PopupMenuDivider(),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              const Icon(Icons.delete_outline_rounded, size: 18, color: CampusColors.error),
                              const SizedBox(width: 10),
                              Text('Delete Listing', style: CampusTextStyles.bodyMD(color: CampusColors.error)),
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
      loading: () => const Center(child: CircularProgressIndicator(color: CampusColors.amber)),
      error: (e, _) => Center(
        child: Text('Error loading marketplace listings: $e',
            style: CampusTextStyles.bodyMD(color: textSecondary)),
      ),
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
      BuildContext context, WidgetRef ref, HousingListing listing) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final titleController = TextEditingController(text: listing.title);
    final rentController = TextEditingController(text: listing.rentAmount.toString());
    final descController = TextEditingController(text: listing.description ?? '');

    try {
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? CampusColors.surfaceDark : CampusColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.lg)),
        title: Text('Edit Accommodation', style: CampusTextStyles.headingMD(color: textPrimary)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                style: CampusTextStyles.bodyMD(color: textPrimary),
                decoration: InputDecoration(
                  labelText: 'Title',
                  labelStyle: CampusTextStyles.bodySM(color: CampusColors.textSecondary),
                ),
              ),
              const SizedBox(height: CampusSpacing.md),
              TextField(
                controller: rentController,
                keyboardType: TextInputType.number,
                style: CampusTextStyles.bodyMD(color: textPrimary),
                decoration: InputDecoration(
                  labelText: 'Rent Amount (₦)',
                  prefixText: '₦ ',
                  labelStyle: CampusTextStyles.bodySM(color: CampusColors.textSecondary),
                ),
              ),
              const SizedBox(height: CampusSpacing.md),
              TextField(
                controller: descController,
                maxLines: 3,
                style: CampusTextStyles.bodyMD(color: textPrimary),
                decoration: InputDecoration(
                  labelText: 'Description',
                  labelStyle: CampusTextStyles.bodySM(color: CampusColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: CampusTextStyles.labelMD(color: CampusColors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: CampusColors.amber,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
            ),
            onPressed: () async {
              final clean = rentController.text.replaceAll(RegExp(r'[^0-9]'), '');
              final newRent = int.tryParse(clean) ?? listing.rentAmount;
              final newTitle = titleController.text.trim();
              if (newTitle.isEmpty) return;

              await ref.read(housingRepositoryProvider).updateListing(listing.id, {
                'title': newTitle,
                'rent_amount': newRent,
                'description': descController.text.trim(),
              });

              ref.invalidate(myHousingProvider);
              ref.invalidate(listingsProvider);
              ref.invalidate(paginatedHousingProvider);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save Changes'),
          ),
        ],
      ),
    );
    } finally {
      titleController.dispose();
      rentController.dispose();
      descController.dispose();
    }
  }

  void _showEditMarketplaceDialog(
      BuildContext context, WidgetRef ref, MarketplaceListing listing) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final titleController = TextEditingController(text: listing.title);
    final priceController = TextEditingController(text: listing.price.toString());
    final descController = TextEditingController(text: listing.description ?? '');

    try {
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? CampusColors.surfaceDark : CampusColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.lg)),
        title: Text('Edit Marketplace Item', style: CampusTextStyles.headingMD(color: textPrimary)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                style: CampusTextStyles.bodyMD(color: textPrimary),
                decoration: InputDecoration(
                  labelText: 'Title',
                  labelStyle: CampusTextStyles.bodySM(color: CampusColors.textSecondary),
                ),
              ),
              const SizedBox(height: CampusSpacing.md),
              TextField(
                controller: priceController,
                keyboardType: TextInputType.number,
                style: CampusTextStyles.bodyMD(color: textPrimary),
                decoration: InputDecoration(
                  labelText: 'Price (₦)',
                  prefixText: '₦ ',
                  labelStyle: CampusTextStyles.bodySM(color: CampusColors.textSecondary),
                ),
              ),
              const SizedBox(height: CampusSpacing.md),
              TextField(
                controller: descController,
                maxLines: 3,
                style: CampusTextStyles.bodyMD(color: textPrimary),
                decoration: InputDecoration(
                  labelText: 'Description',
                  labelStyle: CampusTextStyles.bodySM(color: CampusColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: CampusTextStyles.labelMD(color: CampusColors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: CampusColors.amber,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
            ),
            onPressed: () async {
              final clean = priceController.text.replaceAll(RegExp(r'[^0-9]'), '');
              final newPrice = int.tryParse(clean) ?? listing.price;
              final newTitle = titleController.text.trim();
              if (newTitle.isEmpty) return;

              await ref.read(marketplaceRepositoryProvider).updateListing(listing.id, {
                'title': newTitle,
                'price': newPrice,
                'description': descController.text.trim(),
              });

              ref.invalidate(myMarketplaceProvider);
              ref.invalidate(marketplaceListingsProvider);
              ref.invalidate(paginatedMarketplaceProvider);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save Changes'),
          ),
        ],
      ),
    );
    } finally {
      titleController.dispose();
      priceController.dispose();
      descController.dispose();
    }
  }

  void _showDeleteConfirmation(BuildContext context,
      {required String title, required String message, required VoidCallback onConfirm}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? CampusColors.surfaceDark : CampusColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.lg)),
        title: Text(title, style: CampusTextStyles.headingMD(color: textPrimary)),
        content: Text(message, style: CampusTextStyles.bodyMD(color: isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: CampusTextStyles.labelMD(color: CampusColors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: CampusColors.error,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
            ),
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
