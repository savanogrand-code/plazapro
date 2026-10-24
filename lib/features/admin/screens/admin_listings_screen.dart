import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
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
    final plaza = context.plaza;
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    final marketplaceAsync = ref.watch(adminMarketplaceListingsProvider);
    final housingAsync = ref.watch(adminHousingListingsProvider);
    final servicesAsync = ref.watch(adminServicesListingsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        title: const Text('Content & Listing Moderation', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: plaza.accent,
          labelColor: plaza.accent,
          unselectedLabelColor: plaza.textSecondary,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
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
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(14),
              ),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Filter listings by title or seller...',
                  hintStyle: TextStyle(color: plaza.textSecondary, fontSize: 13),
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
                onChanged: (val) => setState(() => _searchQuery = val.toLowerCase()),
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
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(child: Text('Error loading marketplace: $e')),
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
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(child: Text('Error loading hostels: $e')),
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
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(child: Text('Error loading services: $e')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMarketplaceList(List<MarketplaceListing> listings, bool isDark, NumberFormat currency) {
    final plaza = context.plaza;
    if (listings.isEmpty) {
      return const Center(child: Text('No marketplace listings found.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(AppSpacing.lg),
      itemCount: listings.length,
      itemBuilder: (context, index) {
        final item = listings[index];
        final isDelisted = item.status == 'delisted' || item.status == 'sold' || item.status == 'rejected';

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(
                      '${item.category} • ${currency.format(item.price)}',
                      style: TextStyle(color: plaza.accent, fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: (isDelisted ? Colors.redAccent : Colors.green).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        item.status.toUpperCase(),
                        style: TextStyle(
                          color: isDelisted ? Colors.redAccent : Colors.green,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(
                  item.status == 'active' ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: item.status == 'active' ? Colors.orange : Colors.green,
                  size: 20,
                ),
                tooltip: item.status == 'active' ? 'Delist' : 'Reactivate',
                onPressed: () {
                  HapticFeedback.lightImpact();
                  ref.read(adminListingsControllerProvider.notifier).toggleMarketplaceStatus(item.id, item.status);
                },
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                tooltip: 'Delete Permanently',
                onPressed: () {
                  HapticFeedback.lightImpact();
                  ref.read(adminListingsControllerProvider.notifier).deleteMarketplaceListing(item.id);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHousingList(List<HousingListing> listings, bool isDark, NumberFormat currency) {
    final plaza = context.plaza;
    if (listings.isEmpty) {
      return const Center(child: Text('No hostel listings found.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(AppSpacing.lg),
      itemCount: listings.length,
      itemBuilder: (context, index) {
        final item = listings[index];
        final isDelisted = item.status == 'delisted' || item.status == 'rented' || item.status == 'rejected';

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(
                      '${item.address ?? "Campus Area"} • ${currency.format(item.rentAmount)}/yr',
                      style: TextStyle(color: plaza.accent, fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: (isDelisted ? Colors.redAccent : Colors.green).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            item.status.toUpperCase(),
                            style: TextStyle(
                              color: isDelisted ? Colors.redAccent : Colors.green,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        if (item.isVerified) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.blue.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.verified_rounded, color: Colors.blue, size: 10),
                                SizedBox(width: 3),
                                Text(
                                  'VERIFIED',
                                  style: TextStyle(
                                    color: Colors.blue,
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
                icon: Icon(
                  item.isVerified ? Icons.verified_rounded : Icons.verified_outlined,
                  color: item.isVerified ? Colors.blue : Colors.grey,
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
                  color: item.status == 'active' ? Colors.orange : Colors.green,
                  size: 20,
                ),
                tooltip: item.status == 'active' ? 'Delist' : 'Reactivate',
                onPressed: () {
                  HapticFeedback.lightImpact();
                  ref.read(adminListingsControllerProvider.notifier).toggleHousingStatus(item.id, item.status);
                },
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                tooltip: 'Delete Permanently',
                onPressed: () {
                  HapticFeedback.lightImpact();
                  ref.read(adminListingsControllerProvider.notifier).deleteHousingListing(item.id);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildServicesList(List<CampusService> services, bool isDark, NumberFormat currency) {
    final plaza = context.plaza;
    if (services.isEmpty) {
      return const Center(child: Text('No freelance services found.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(AppSpacing.lg),
      itemCount: services.length,
      itemBuilder: (context, index) {
        final item = services[index];

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(
                      'by ${item.providerName} • Starts ${currency.format(item.startingPrice)}',
                      style: TextStyle(color: plaza.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(
                  item.status == 'active' ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: item.status == 'active' ? Colors.orange : Colors.green,
                  size: 20,
                ),
                tooltip: item.status == 'active' ? 'Pause Service' : 'Activate Service',
                onPressed: () {
                  HapticFeedback.lightImpact();
                  ref.read(adminListingsControllerProvider.notifier).toggleServiceStatus(item.id, item.status);
                },
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                tooltip: 'Delete Permanently',
                onPressed: () {
                  HapticFeedback.lightImpact();
                  ref.read(adminListingsControllerProvider.notifier).deleteService(item.id);
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
