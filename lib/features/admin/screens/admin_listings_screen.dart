import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/shared/widgets/campus_card.dart';
import 'package:plaza/shared/widgets/campus_empty_state.dart';
import '../providers/admin_listings_provider.dart';
import '../../housing/models/housing_listing.dart';
import '../../marketplace/models/marketplace_listing.dart';
import '../../services/models/service_model.dart';

class AdminListingsScreen extends ConsumerStatefulWidget {
  const AdminListingsScreen({super.key});

  @override
  ConsumerState<AdminListingsScreen> createState() => _AdminListingsScreenState();
}

class _AdminListingsScreenState extends ConsumerState<AdminListingsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);
    final marketplaceAsync = ref.watch(adminMarketplaceListingsProvider);
    final housingAsync = ref.watch(adminHousingListingsProvider);
    final servicesAsync = ref.watch(adminServicesListingsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final surface = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: textPrimary),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
        ),
        title: Text(
          'Listing Moderation',
          style: GoogleFonts.instrumentSerif(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: textPrimary,
          ),
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: CampusColors.amber,
          indicatorWeight: 3,
          labelColor: CampusColors.amber,
          unselectedLabelColor: textSecondary,
          labelStyle: CampusTextStyles.labelMD(color: CampusColors.amber).copyWith(fontWeight: FontWeight.w700),
          unselectedLabelStyle: CampusTextStyles.labelMD(color: textSecondary),
          tabs: const [
            Tab(text: 'Marketplace'),
            Tab(text: 'Hostels'),
            Tab(text: 'Services'),
          ],
        ),
      ),
      body: Column(
        children: [
          // Search input bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.pagePadding, vertical: 10),
            child: Container(
              height: 46,
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(CampusRadius.md),
                border: Border.all(color: border),
              ),
              child: TextField(
                controller: _searchController,
                style: CampusTextStyles.bodyMD(color: textPrimary),
                decoration: InputDecoration(
                  hintText: 'Filter listings by title or seller...',
                  hintStyle: CampusTextStyles.bodySM(color: textSecondary),
                  prefixIcon: const Icon(Icons.search_rounded, size: 18, color: CampusColors.amber),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                onChanged: (val) => setState(() => _searchQuery = val.toLowerCase().trim()),
              ),
            ),
          ),

          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // ── Marketplace Tab ──
                marketplaceAsync.when(
                  data: (listings) {
                    final filtered = listings.where((l) {
                      return l.title.toLowerCase().contains(_searchQuery) ||
                          l.category.toLowerCase().contains(_searchQuery);
                    }).toList();
                    return _buildMarketplaceList(filtered, isDark, currencyFormatter);
                  },
                  loading: () => const Center(child: CircularProgressIndicator(color: CampusColors.amber)),
                  error: (e, _) => Center(child: Text('Error: $e', style: CampusTextStyles.bodyMD(color: CampusColors.error))),
                ),

                // ── Housing Tab ──
                housingAsync.when(
                  data: (listings) {
                    final filtered = listings.where((l) {
                      return l.title.toLowerCase().contains(_searchQuery) ||
                          (l.address ?? '').toLowerCase().contains(_searchQuery);
                    }).toList();
                    return _buildHousingList(filtered, isDark, currencyFormatter);
                  },
                  loading: () => const Center(child: CircularProgressIndicator(color: CampusColors.amber)),
                  error: (e, _) => Center(child: Text('Error: $e', style: CampusTextStyles.bodyMD(color: CampusColors.error))),
                ),

                // ── Services Tab ──
                servicesAsync.when(
                  data: (services) {
                    final filtered = services.where((s) {
                      return s.title.toLowerCase().contains(_searchQuery) ||
                          s.providerName.toLowerCase().contains(_searchQuery) ||
                          s.category.displayName.toLowerCase().contains(_searchQuery);
                    }).toList();
                    return _buildServicesList(filtered, isDark, currencyFormatter);
                  },
                  loading: () => const Center(child: CircularProgressIndicator(color: CampusColors.amber)),
                  error: (e, _) => Center(child: Text('Error: $e', style: CampusTextStyles.bodyMD(color: CampusColors.error))),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMarketplaceList(List<MarketplaceListing> listings, bool isDark, NumberFormat currency) {
    if (listings.isEmpty) {
      return Center(
        child: CampusEmptyState(
          icon: Icons.storefront_outlined,
          title: 'No Marketplace Listings',
          body: 'No items match your search filter.',
          ctaLabel: 'Refresh',
          onCta: () => ref.invalidate(adminMarketplaceListingsProvider),
        ),
      );
    }

    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;

    return ListView.separated(
      padding: const EdgeInsets.symmetric(
        horizontal: CampusSpacing.pagePadding,
        vertical: CampusSpacing.sm,
      ),
      itemCount: listings.length,
      separatorBuilder: (_, index) => const SizedBox(height: CampusSpacing.sm),
      itemBuilder: (context, index) {
        final item = listings[index];
        final isDelisted = item.status == 'delisted' || item.status == 'sold' || item.status == 'rejected';

        return CampusCard(
          padding: const EdgeInsets.all(CampusSpacing.md),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: CampusTextStyles.headingSM(color: textPrimary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${item.category} • ${currency.format(item.price)}',
                      style: CampusTextStyles.bodySM(color: CampusColors.amber).copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: (isDelisted ? CampusColors.error : CampusColors.success).withAlpha(isDark ? 35 : 20),
                            borderRadius: BorderRadius.circular(CampusRadius.xs),
                          ),
                          child: Text(
                            item.status.toUpperCase(),
                            style: CampusTextStyles.labelSM(
                              color: isDelisted ? CampusColors.error : CampusColors.success,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Boost Action Button
              IconButton(
                icon: const Icon(Icons.rocket_launch_rounded, color: CampusColors.amber, size: 20),
                tooltip: 'Boost Listing (Pin to Top)',
                onPressed: () => _showBoostDialog(
                  context: context,
                  title: item.title,
                  onBoost: (days) async {
                    final ok = await ref.read(adminListingsControllerProvider.notifier).boostMarketplaceListing(item.id, days);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(ok ? '🚀 Listing boosted for $days days!' : 'Failed to boost listing'),
                          backgroundColor: ok ? CampusColors.success : CampusColors.error,
                        ),
                      );
                    }
                  },
                  onRemove: () async {
                    await ref.read(adminListingsControllerProvider.notifier).removeMarketplaceBoost(item.id);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Listing boost removed')),
                      );
                    }
                  },
                ),
              ),
              IconButton(
                icon: Icon(
                  item.status == 'active' ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: item.status == 'active' ? CampusColors.amber : CampusColors.success,
                  size: 20,
                ),
                tooltip: item.status == 'active' ? 'Delist' : 'Reactivate',
                onPressed: () {
                  HapticFeedback.lightImpact();
                  ref.read(adminListingsControllerProvider.notifier).toggleMarketplaceStatus(item.id, item.status);
                },
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, color: CampusColors.error, size: 20),
                tooltip: 'Delete Permanently',
                onPressed: () => _confirmDelete(
                  context,
                  item.title,
                  () => ref.read(adminListingsControllerProvider.notifier).deleteMarketplaceListing(item.id),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHousingList(List<HousingListing> listings, bool isDark, NumberFormat currency) {
    if (listings.isEmpty) {
      return Center(
        child: CampusEmptyState(
          icon: Icons.hotel_rounded,
          title: 'No Hostel Listings',
          body: 'No campus accommodation listings match your search.',
          ctaLabel: 'Refresh',
          onCta: () => ref.invalidate(adminHousingListingsProvider),
        ),
      );
    }

    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return ListView.separated(
      padding: const EdgeInsets.symmetric(
        horizontal: CampusSpacing.pagePadding,
        vertical: CampusSpacing.sm,
      ),
      itemCount: listings.length,
      separatorBuilder: (_, index) => const SizedBox(height: CampusSpacing.sm),
      itemBuilder: (context, index) {
        final item = listings[index];
        final isDelisted = item.status == 'delisted' || item.status == 'rented' || item.status == 'rejected';

        return CampusCard(
          padding: const EdgeInsets.all(CampusSpacing.md),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: CampusTextStyles.headingSM(color: textPrimary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${item.address ?? "Campus Area"} • ${currency.format(item.rentAmount)}/yr',
                      style: CampusTextStyles.bodySM(color: CampusColors.amber).copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: (isDelisted ? CampusColors.error : CampusColors.success).withAlpha(isDark ? 35 : 20),
                            borderRadius: BorderRadius.circular(CampusRadius.xs),
                          ),
                          child: Text(
                            item.status.toUpperCase(),
                            style: CampusTextStyles.labelSM(
                              color: isDelisted ? CampusColors.error : CampusColors.success,
                            ),
                          ),
                        ),
                        if (item.isVerified) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: CampusColors.info.withAlpha(isDark ? 35 : 20),
                              borderRadius: BorderRadius.circular(CampusRadius.xs),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.verified_rounded, color: CampusColors.info, size: 10),
                                SizedBox(width: 3),
                                Text(
                                  'VERIFIED',
                                  style: TextStyle(
                                    color: CampusColors.info,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.rocket_launch_rounded, color: CampusColors.amber, size: 20),
                tooltip: 'Boost Hostel (Pin to Top)',
                onPressed: () => _showBoostDialog(
                  context: context,
                  title: item.title,
                  onBoost: (days) async {
                    final ok = await ref.read(adminListingsControllerProvider.notifier).boostHousingListing(item.id, days);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(ok ? '🚀 Hostel boosted for $days days!' : 'Failed to boost hostel'),
                          backgroundColor: ok ? CampusColors.success : CampusColors.error,
                        ),
                      );
                    }
                  },
                  onRemove: () async {
                    await ref.read(adminListingsControllerProvider.notifier).removeHousingBoost(item.id);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Hostel boost removed')),
                      );
                    }
                  },
                ),
              ),
              IconButton(
                icon: Icon(
                  item.isVerified ? Icons.verified_rounded : Icons.verified_outlined,
                  color: item.isVerified ? CampusColors.info : textSecondary,
                  size: 20,
                ),
                tooltip: item.isVerified ? 'Revoke Verification' : 'Verify Lodge',
                onPressed: () {
                  HapticFeedback.lightImpact();
                  ref.read(adminListingsControllerProvider.notifier).toggleHousingVerification(item.id, item.isVerified);
                },
              ),
              IconButton(
                icon: Icon(
                  item.status == 'active' ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: item.status == 'active' ? CampusColors.amber : CampusColors.success,
                  size: 20,
                ),
                tooltip: item.status == 'active' ? 'Delist' : 'Reactivate',
                onPressed: () {
                  HapticFeedback.lightImpact();
                  ref.read(adminListingsControllerProvider.notifier).toggleHousingStatus(item.id, item.status);
                },
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, color: CampusColors.error, size: 20),
                tooltip: 'Delete Permanently',
                onPressed: () => _confirmDelete(
                  context,
                  item.title,
                  () => ref.read(adminListingsControllerProvider.notifier).deleteHousingListing(item.id),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildServicesList(List<CampusService> services, bool isDark, NumberFormat currency) {
    if (services.isEmpty) {
      return Center(
        child: CampusEmptyState(
          icon: Icons.design_services_outlined,
          title: 'No Services Found',
          body: 'No student freelance services match your filter.',
          ctaLabel: 'Refresh',
          onCta: () => ref.invalidate(adminServicesListingsProvider),
        ),
      );
    }

    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return ListView.separated(
      padding: const EdgeInsets.symmetric(
        horizontal: CampusSpacing.pagePadding,
        vertical: CampusSpacing.sm,
      ),
      itemCount: services.length,
      separatorBuilder: (_, index) => const SizedBox(height: CampusSpacing.sm),
      itemBuilder: (context, index) {
        final item = services[index];

        return CampusCard(
          padding: const EdgeInsets.all(CampusSpacing.md),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: CampusTextStyles.headingSM(color: textPrimary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'by ${item.providerName} • Starts ${currency.format(item.startingPrice)}',
                      style: CampusTextStyles.bodySM(color: textSecondary),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(
                  item.status == 'active' ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: item.status == 'active' ? CampusColors.amber : CampusColors.success,
                  size: 20,
                ),
                tooltip: item.status == 'active' ? 'Pause Service' : 'Activate Service',
                onPressed: () {
                  HapticFeedback.lightImpact();
                  ref.read(adminListingsControllerProvider.notifier).toggleServiceStatus(item.id, item.status);
                },
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, color: CampusColors.error, size: 20),
                tooltip: 'Delete Permanently',
                onPressed: () => _confirmDelete(
                  context,
                  item.title,
                  () => ref.read(adminListingsControllerProvider.notifier).deleteService(item.id),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showBoostDialog({
    required BuildContext context,
    required String title,
    required Future<void> Function(int days) onBoost,
    required Future<void> Function() onRemove,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? CampusColors.surfaceDark : CampusColors.surface,
        title: Row(
          children: [
            const Icon(Icons.rocket_launch_rounded, color: CampusColors.amber, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Boost Listing', style: CampusTextStyles.headingMD(color: textPrimary)),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Feature "$title" at the top of search & campus feeds for a set duration.',
              style: CampusTextStyles.bodySM(color: isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary),
            ),
            const SizedBox(height: CampusSpacing.md),
            ListTile(
              leading: const Icon(Icons.flash_on_rounded, color: CampusColors.amber),
              title: Text('1 Day Boost', style: CampusTextStyles.bodyMD(color: textPrimary)),
              onTap: () {
                Navigator.pop(ctx);
                onBoost(1);
              },
            ),
            ListTile(
              leading: const Icon(Icons.flash_on_rounded, color: CampusColors.amber),
              title: Text('3 Days Boost', style: CampusTextStyles.bodyMD(color: textPrimary)),
              onTap: () {
                Navigator.pop(ctx);
                onBoost(3);
              },
            ),
            ListTile(
              leading: const Icon(Icons.star_rounded, color: CampusColors.amber),
              title: Text('7 Days Featured (1 Week)', style: CampusTextStyles.bodyMD(color: textPrimary)),
              onTap: () {
                Navigator.pop(ctx);
                onBoost(7);
              },
            ),
            ListTile(
              leading: const Icon(Icons.workspace_premium_rounded, color: CampusColors.amber),
              title: Text('30 Days Month Pass', style: CampusTextStyles.bodyMD(color: textPrimary)),
              onTap: () {
                Navigator.pop(ctx);
                onBoost(30);
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.close_rounded, color: CampusColors.error),
              title: Text('Remove Active Boost', style: CampusTextStyles.bodyMD(color: CampusColors.error)),
              onTap: () {
                Navigator.pop(ctx);
                onRemove();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, String title, Future<void> Function() onDelete) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? CampusColors.surfaceDark : CampusColors.surface,
        title: Text('Delete Listing?', style: CampusTextStyles.headingMD(color: textPrimary)),
        content: Text(
          'Are you sure you want to permanently delete "$title"? This cannot be undone.',
          style: CampusTextStyles.bodySM(color: isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: CampusTextStyles.buttonMD(color: CampusColors.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await onDelete();
            },
            style: ElevatedButton.styleFrom(backgroundColor: CampusColors.error),
            child: Text('Delete', style: CampusTextStyles.buttonMD(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
