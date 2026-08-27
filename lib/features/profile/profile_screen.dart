import 'package:flutter/material.dart';
import '../../core/utils/cloudinary_url_helper.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:plaza/core/theme/app_theme.dart';
import '../auth/models/user_profile.dart';
import '../auth/providers/auth_provider.dart';
import '../chat/models/review_model.dart';
import '../chat/providers/deal_provider.dart';
import '../create/widgets/create_bottom_sheet.dart';
import '../housing/models/housing_listing.dart';
import '../marketplace/models/marketplace_listing.dart';
import 'models/campus_badge.dart';
import 'providers/achievement_provider.dart';
import 'widgets/profile_share_dialog.dart';

final myActiveHousingProvider = FutureProvider.autoDispose.family<List<HousingListing>, String>((ref, userId) async {
  final res = await Supabase.instance.client
      .from('listings')
      .select()
      .eq('owner_id', userId)
      .order('created_at', ascending: false);
  return (res as List).map((e) => HousingListing.fromJson(e)).toList();
});

final myActiveMarketplaceProvider = FutureProvider.autoDispose.family<List<MarketplaceListing>, String>((ref, userId) async {
  final res = await Supabase.instance.client
      .from('marketplace_listings')
      .select()
      .eq('seller_id', userId)
      .order('created_at', ascending: false);
  return (res as List).map((e) => MarketplaceListing.fromJson(e)).toList();
});

final userStatsProvider = FutureProvider.autoDispose.family<Map<String, int>, String>((ref, userId) async {
  final supabase = Supabase.instance.client;

  final housingRes = await supabase.from('listings').select('id, status, rent_amount').eq('owner_id', userId);
  final marketplaceRes = await supabase.from('marketplace_listings').select('id, status, price').eq('seller_id', userId);

  int soldCount = 0;
  int totalRevenue = 0;

  for (var h in housingRes) {
    if (h['status'] == 'rented') {
      soldCount++;
      totalRevenue += (h['rent_amount'] as int? ?? 0);
    }
  }
  for (var m in marketplaceRes) {
    if (m['status'] == 'sold') {
      soldCount++;
      totalRevenue += (m['price'] as int? ?? 0);
    }
  }

  return {
    'total_listings': housingRes.length + marketplaceRes.length,
    'sold_listings': soldCount,
    'active_listings': (housingRes.length + marketplaceRes.length) - soldCount,
    'total_revenue': totalRevenue,
  };
});

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final profile = ref.watch(userProfileProvider).value;

    if (profile == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final isVerified = profile.verificationStatus == 'verified';
    final statsState = ref.watch(userStatsProvider(profile.id));
    final housingAsync = ref.watch(myActiveHousingProvider(profile.id));
    final marketplaceAsync = ref.watch(myActiveMarketplaceProvider(profile.id));
    final reviewsAsync = ref.watch(userReviewsProvider(profile.id));
    final achievementsAsync = ref.watch(userAchievementsProvider);
    final unlockedBadgeIds = achievementsAsync.value ?? [];

    final int activeListings = statsState.value?['active_listings'] ?? 0;
    final int itemsSold = statsState.value?['sold_listings'] ?? 0;
    final reviews = reviewsAsync.value ?? [];
    final double avgRating = reviews.isNotEmpty
        ? reviews.map((r) => r.rating).reduce((a, b) => a + b) / reviews.length
        : 5.0;

    final username = (profile.fullName ?? 'plaza_user')
        .toLowerCase()
        .replaceAll(' ', '_');

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '@$username',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
            ),
            if (isVerified) ...[
              const SizedBox(width: 5),
              const Icon(Icons.verified_rounded, color: Colors.blue, size: 18),
            ],
          ],
        ),
        backgroundColor: plaza.bg,
        elevation: 0,
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline_rounded, size: 22),
            tooltip: 'Create Listing',
            onPressed: () {
              HapticFeedback.lightImpact();
              if (profile.role == 'student') {
                context.push('/create-marketplace-listing');
              } else {
                CreateBottomSheet.show(context);
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.menu_rounded, size: 24),
            tooltip: 'Settings & Security',
            onPressed: () => context.push('/profile-settings'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) {
          return [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Column(
                  children: [
                    // ── 1. Top Identity Row (Avatar + 3 Stats) ──
                    Row(
                      children: [
                        // Avatar with Gradient Ring
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [plaza.accent, Colors.blue.shade400],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: CircleAvatar(
                            radius: 38,
                            backgroundColor: plaza.bg,
                            child: CircleAvatar(
                              radius: 35,
                              backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.15),
                              backgroundImage: profile.avatarUrl != null ? CachedNetworkImageProvider(CloudinaryUrl.avatar(profile.avatarUrl!)) : null,
                              child: profile.avatarUrl == null
                                  ? Text(
                                      (profile.fullName ?? 'U').isNotEmpty
                                          ? (profile.fullName ?? 'U').substring(0, 1).toUpperCase()
                                          : 'U',
                                      style: TextStyle(
                                        color: theme.colorScheme.primary,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 26,
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 20),

                        // 3-Stat Counter Strip
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _buildStatColumn('$activeListings', 'Listings'),
                              _buildStatColumn('$itemsSold', 'Deals Sold'),
                              _buildStatColumn('${avgRating.toStringAsFixed(1)} ★', 'Trust Rating'),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // ── 2. Bio & Student Metadata ──
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.fullName ?? 'Plaza Student',
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: (profile.role == 'landlord' ? Colors.green : Colors.blue).withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  profile.role == 'landlord' ? 'Verified Host / Agent' : 'Student Creator',
                                  style: TextStyle(
                                    color: profile.role == 'landlord' ? Colors.green : Colors.blue,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'FULAFIA Campus',
                                style: TextStyle(color: plaza.textSecondary, fontSize: 12),
                              ),
                            ],
                          ),
                          if (profile.bio != null && profile.bio!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              profile.bio!,
                              style: theme.textTheme.bodyMedium?.copyWith(height: 1.3, fontSize: 13),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // ── 3. Action Buttons Row ──
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => context.push('/edit-profile'),
                            style: OutlinedButton.styleFrom(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              side: BorderSide(color: isDark ? Colors.white24 : Colors.black12),
                            ),
                            child: const Text('Edit Profile', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              HapticFeedback.lightImpact();
                              ProfileShareDialog.show(context, profile);
                            },
                            style: OutlinedButton.styleFrom(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              side: BorderSide(color: isDark ? Colors.white24 : Colors.black12),
                            ),
                            child: Text(
                              profile.role == 'landlord' ? 'Share Portfolio' : 'Share Store',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            if (profile.role == 'landlord') {
                              context.push('/create-listing');
                            } else {
                              context.push('/create-marketplace-listing');
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: profile.role == 'landlord' ? Colors.green : plaza.accent,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          ),
                          child: Text(
                            profile.role == 'landlord' ? '+ Add Lodge' : '+ Sell',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // ── 3.5 Landlord Quick Hub Banner (If Landlord) ──
                    if (profile.role == 'landlord' || profile.role == 'both') ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.green.withValues(alpha: isDark ? 0.12 : 0.08),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.green.withValues(alpha: 0.2),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.apartment_rounded, color: Colors.green, size: 20),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Property Host Center',
                                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Colors.green),
                                  ),
                                  Text(
                                    '${housingAsync.value?.length ?? 0} Listed Lodges • ${housingAsync.value?.where((h) => h.status == 'active').length ?? 0} Active Lodges',
                                    style: TextStyle(fontSize: 11, color: plaza.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () => context.push('/create-listing'),
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.green,
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                visualDensity: VisualDensity.compact,
                              ),
                              child: const Text('+ New Lodge', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // ── 4. Campus Trust Badges Strip ──
                    _buildBadgesStrip(context, profile, unlockedBadgeIds, plaza, isDark),
                  ],
                ),
              ),
            ),

            // ── 5. Sticky Tab Bar ──
            SliverPersistentHeader(
              pinned: true,
              delegate: _SliverTabBarDelegate(
                TabBar(
                  controller: _tabController,
                  indicatorColor: profile.role == 'landlord' ? Colors.green : plaza.accent,
                  indicatorWeight: 3,
                  labelColor: profile.role == 'landlord' ? Colors.green : plaza.accent,
                  unselectedLabelColor: isDark ? Colors.white54 : Colors.black54,
                  tabs: [
                    Tab(
                      icon: Icon(profile.role == 'landlord' ? Icons.apartment_rounded : Icons.grid_view_rounded, size: 20),
                      text: profile.role == 'landlord' ? 'Properties' : 'My Shop',
                    ),
                    Tab(
                      icon: const Icon(Icons.star_rounded, size: 20),
                      text: profile.role == 'landlord' ? 'Tenant Reviews' : 'Reviews',
                    ),
                    Tab(
                      icon: const Icon(Icons.military_tech_rounded, size: 20),
                      text: profile.role == 'landlord' ? 'Trust Badges' : 'Trophies',
                    ),
                  ],
                ),
                backgroundColor: plaza.bg,
              ),
            ),
          ];
        },
        body: TabBarView(
          controller: _tabController,
          children: [
            // Tab 1: My Shop (Photo Grid)
            _buildShopGrid(context, housingAsync, marketplaceAsync, isDark),

            // Tab 2: Reviews
            _buildReviewsTab(context, reviewsAsync, isDark),

            // Tab 3: Badges
            _buildBadgesTab(context, profile, unlockedBadgeIds, isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildStatColumn(String value, String label) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(color: context.plaza.textSecondary, fontSize: 11, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _buildBadgesStrip(
    BuildContext context,
    UserProfile profile,
    List<String> unlockedBadgeIds,
    PlazaThemeExtension plaza,
    bool isDark,
  ) {
    final badges = CampusBadge.getBadgesWithUnlockedList(
      unlockedBadgeIds,
      isVerified: profile.verificationStatus == 'verified' || profile.isVerified,
    );

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: badges.where((b) => b.isUnlocked).map((badge) {
          return Container(
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: badge.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: badge.color.withValues(alpha: 0.3)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(badge.iconData, size: 14, color: badge.color),
                const SizedBox(width: 5),
                Text(
                  badge.title,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: badge.color),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // ── TAB 1: MY SHOP GRID ──
  Widget _buildShopGrid(
    BuildContext context,
    AsyncValue<List<HousingListing>> housingAsync,
    AsyncValue<List<MarketplaceListing>> marketAsync,
    bool isDark,
  ) {
    final plaza = context.plaza;
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    final housingList = housingAsync.value ?? [];
    final marketList = marketAsync.value ?? [];
    final totalItems = housingList.length + marketList.length;

    if (housingAsync.isLoading || marketAsync.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (totalItems == 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.storefront_outlined, size: 56, color: plaza.textSecondary),
              const SizedBox(height: 14),
              const Text('No items in your store yet', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 6),
              Text(
                'List your hostels, electronics, textbooks, and room gear to start trading on campus.',
                textAlign: TextAlign.center,
                style: TextStyle(color: plaza.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: () => context.push('/create-marketplace-listing'),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Post First Item'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: plaza.accent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.75,
      ),
      itemCount: totalItems,
      itemBuilder: (context, index) {
        if (index < marketList.length) {
          final item = marketList[index];
          final photo = item.photos.isNotEmpty ? item.photos.first : null;
          final isSold = item.status == 'sold';

          return GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              context.push('/marketplace/${item.id}');
            },
            child: Container(
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        photo != null
                            ? CachedNetworkImage(
  imageUrl: CloudinaryUrl.thumbnail(photo),
  memCacheWidth: 400, fit: BoxFit.cover, width: double.infinity, height: double.infinity,
  placeholder: (context, url) => Container(
    color: Colors.grey.shade200,
    child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
  ),
  errorWidget: (context, url, error) => Container(
    color: Colors.grey.shade300,
    child: const Center(child: Icon(Icons.broken_image_rounded, color: Colors.grey)),
  ),
)
                            : Container(
                                color: plaza.accent.withValues(alpha: 0.08),
                                child: Center(child: Icon(Icons.shopping_bag_outlined, color: plaza.accent, size: 36)),
                              ),
                        if (isSold)
                          Positioned(
                            top: 8,
                            left: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.black87,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'SOLD',
                                style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 2),
                        Text(currencyFormatter.format(item.price), style: TextStyle(color: isSold ? Colors.grey : plaza.accent, fontWeight: FontWeight.w900, fontSize: 13)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        } else {
          final lodge = housingList[index - marketList.length];
          final photo = lodge.photos.isNotEmpty ? lodge.photos.first : null;
          final isRented = lodge.status == 'rented';

          return GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              context.push('/listing/${lodge.id}');
            },
            child: Container(
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        photo != null
                            ? CachedNetworkImage(
  imageUrl: CloudinaryUrl.thumbnail(photo),
  memCacheWidth: 400, fit: BoxFit.cover, width: double.infinity, height: double.infinity,
  placeholder: (context, url) => Container(
    color: Colors.grey.shade200,
    child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
  ),
  errorWidget: (context, url, error) => Container(
    color: Colors.grey.shade300,
    child: const Center(child: Icon(Icons.broken_image_rounded, color: Colors.grey)),
  ),
)
                            : Container(
                                color: Colors.green.withValues(alpha: 0.08),
                                child: const Center(child: Icon(Icons.apartment_rounded, color: Colors.green, size: 36)),
                              ),
                        if (isRented)
                          Positioned(
                            top: 8,
                            left: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.redAccent,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'RENTED',
                                style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(lodge.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 2),
                        Text('₦${lodge.rentAmount}/${lodge.rentPeriod}', style: TextStyle(color: isRented ? Colors.grey : Colors.green, fontWeight: FontWeight.w900, fontSize: 13)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }
      },
    );
  }

  // ── TAB 2: REVIEWS ──
  Widget _buildReviewsTab(BuildContext context, AsyncValue<List<ReviewModel>> reviewsAsync, bool isDark) {
    final plaza = context.plaza;

    return reviewsAsync.when(
      data: (reviews) {
        if (reviews.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.rate_review_outlined, size: 52, color: plaza.textSecondary),
                  const SizedBox(height: 14),
                  const Text('No student reviews yet', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 6),
                  Text(
                    'Complete deals and deliver items to collect verified student feedback and boost your campus reputation.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: plaza.textSecondary, fontSize: 13),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          itemCount: reviews.length,
          itemBuilder: (context, index) {
            final rev = reviews[index];
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Row(
                        children: List.generate(
                          5,
                          (i) => Icon(
                            i < rev.rating ? Icons.star_rounded : Icons.star_border_rounded,
                            color: Colors.amber.shade500,
                            size: 16,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        DateFormat.yMMMd().format(rev.createdAt),
                        style: TextStyle(color: plaza.textSecondary, fontSize: 11),
                      ),
                    ],
                  ),
                  if (rev.comment != null && rev.comment!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(rev.comment!, style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.4)),
                  ],
                ],
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }

  // ── TAB 3: BADGES & ACHIEVEMENTS ──
  Widget _buildBadgesTab(
    BuildContext context,
    UserProfile profile,
    List<String> unlockedBadgeIds,
    bool isDark,
  ) {
    final plaza = context.plaza;
    final badges = CampusBadge.getBadgesWithUnlockedList(
      unlockedBadgeIds,
      isVerified: profile.verificationStatus == 'verified' || profile.isVerified,
    );

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      itemCount: badges.length,
      itemBuilder: (context, index) {
        final b = badges[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: b.isUnlocked
                ? b.color.withValues(alpha: isDark ? 0.12 : 0.06)
                : (isDark ? Colors.white.withValues(alpha: 0.02) : Colors.black.withValues(alpha: 0.02)),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: b.isUnlocked ? b.color.withValues(alpha: 0.3) : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: b.isUnlocked ? b.color.withValues(alpha: 0.2) : Colors.grey.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(b.iconData, color: b.isUnlocked ? b.color : Colors.grey, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(b.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                        const Spacer(),
                        if (b.isUnlocked)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(color: b.color, borderRadius: BorderRadius.circular(8)),
                            child: const Text('UNLOCKED', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
                          )
                        else
                          Text('Locked', style: TextStyle(color: plaza.textSecondary, fontSize: 11)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(b.description, style: TextStyle(color: plaza.textSecondary, fontSize: 12, height: 1.3)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SliverTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  final Color backgroundColor;

  _SliverTabBarDelegate(this.tabBar, {required this.backgroundColor});

  @override
  double get minExtent => tabBar.preferredSize.height;
  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: backgroundColor,
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverTabBarDelegate oldDelegate) {
    return oldDelegate.tabBar != tabBar || oldDelegate.backgroundColor != backgroundColor;
  }
}
