import 'package:flutter/material.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/theme/app_colors.dart';
import '../../core/utils/cloudinary_url_helper.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/theme/app_theme.dart';
import '../auth/providers/auth_provider.dart';
import '../chat/models/review_model.dart';
import '../chat/providers/deal_provider.dart';
import '../favorites/providers/favorites_provider.dart';
import '../favorites/screens/saved_screen.dart';
import '../housing/models/housing_listing.dart';
import '../marketplace/models/marketplace_listing.dart';
import 'providers/profile_providers.dart';

import 'package:google_fonts/google_fonts.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/shared/widgets/campus_switcher_sheet.dart';
import '../chat/providers/chat_provider.dart';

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
    final activeCampus = ref.watch(activeCampusProvider);

    if (profile == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final isVerified = profile.verificationStatus == 'verified';
    final housingAsync = ref.watch(myActiveHousingProvider(profile.id));
    final marketplaceAsync = ref.watch(myActiveMarketplaceProvider(profile.id));
    final reviewsAsync = ref.watch(userReviewsProvider(profile.id));
    final favorites = ref.watch(userFavoritesProvider).value ?? [];
    final conversations = ref.watch(userConversationsStreamProvider).value ?? [];

    final totalListingsCount = (housingAsync.value?.length ?? 0) + (marketplaceAsync.value?.length ?? 0);
    final totalSavedCount = favorites.length;
    final totalChatsCount = conversations.length;

    // Recent items for "Your Plaza activity"
    final recentMarketplace = (marketplaceAsync.value != null && marketplaceAsync.value!.isNotEmpty)
        ? marketplaceAsync.value!.first
        : null;
    final recentHousing = (housingAsync.value != null && housingAsync.value!.isNotEmpty)
        ? housingAsync.value!.first
        : null;

    return Scaffold(
      backgroundColor: plaza.bg,
      body: SafeArea(
        child: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) {
            return [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Top Row: Avatar & Name/Verification ──
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 44,
                            backgroundColor: plaza.accent.withValues(alpha: 0.15),
                            backgroundImage: profile.avatarUrl != null
                                ? CachedNetworkImageProvider(CloudinaryUrl.avatar(profile.avatarUrl!))
                                : null,
                            child: profile.avatarUrl == null
                                ? Text(
                                    (profile.fullName ?? 'U').isNotEmpty
                                        ? (profile.fullName ?? 'U').substring(0, 1).toUpperCase()
                                        : 'U',
                                    style: TextStyle(
                                      color: plaza.accent,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 28,
                                    ),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 20),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        profile.fullName ?? 'David Adamu',
                                        style: GoogleFonts.instrumentSerif(
                                          fontSize: 32,
                                          fontWeight: FontWeight.normal,
                                          color: isDark ? Colors.white : const Color(0xFF1C1917),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(
                                      Icons.check_circle_rounded,
                                      color: isVerified ? plaza.accent : plaza.accent.withValues(alpha: 0.5),
                                      size: 20,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    GestureDetector(
                                      onTap: () {
                                        HapticFeedback.lightImpact();
                                        CampusSwitcherSheet.show(context);
                                      },
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            activeCampus.shortName,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: plaza.accent,
                                            ),
                                          ),
                                          const SizedBox(width: 2),
                                          Icon(
                                            Icons.keyboard_arrow_down_rounded,
                                            size: 16,
                                            color: plaza.accent,
                                          ),
                                        ],
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 6),
                                      child: Text('•', style: TextStyle(color: plaza.accent, fontSize: 14)),
                                    ),
                                    Text(
                                      profile.role == 'landlord'
                                          ? 'Verified Host'
                                          : (isVerified ? 'Verified student' : 'Student'),
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: plaza.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // ── 3-Column Stats Row (Listings | Saved | Chats) ──
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Row(
                          children: [
                            Expanded(
                              child: _buildStatItem(
                                count: '$totalListingsCount',
                                label: 'Listings',
                                isDark: isDark,
                                plaza: plaza,
                                onTap: () => _tabController.animateTo(0),
                              ),
                            ),
                            Container(height: 28, width: 1, color: isDark ? Colors.white12 : const Color(0xFFE9E1D5)),
                            Expanded(
                              child: _buildStatItem(
                                count: '$totalSavedCount',
                                label: 'Saved',
                                isDark: isDark,
                                plaza: plaza,
                                onTap: () => context.push('/saved'),
                              ),
                            ),
                            Container(height: 28, width: 1, color: isDark ? Colors.white12 : const Color(0xFFE9E1D5)),
                            Expanded(
                              child: _buildStatItem(
                                count: '$totalChatsCount',
                                label: 'Chats',
                                isDark: isDark,
                                plaza: plaza,
                                onTap: () => context.push('/chats'),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // ── "Your Plaza activity" Card ──
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF161514) : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isDark ? Colors.white10 : const Color(0xFFE9E1D5),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.bar_chart_rounded, color: plaza.accent, size: 20),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Your Plaza activity',
                                      style: GoogleFonts.instrumentSerif(
                                        fontSize: 20,
                                        fontWeight: FontWeight.normal,
                                        color: isDark ? Colors.white : const Color(0xFF1C1917),
                                      ),
                                    ),
                                  ],
                                ),
                                InkWell(
                                  onTap: () => _tabController.animateTo(0),
                                  child: Row(
                                    children: [
                                      Text(
                                        'View all',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: plaza.accent,
                                        ),
                                      ),
                                      const SizedBox(width: 2),
                                      Icon(Icons.chevron_right_rounded, size: 16, color: plaza.accent),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                // Recent listing tile
                                Expanded(
                                  child: _buildActivityItem(
                                    context: context,
                                    label: 'Recent listing',
                                    title: recentMarketplace?.title ?? recentHousing?.title ?? 'Single Room in North Gate',
                                    badgeText: 'Active',
                                    badgeColor: const Color(0xFF107C41),
                                    priceText: recentMarketplace != null
                                        ? '₦${NumberFormat("#,##0").format(recentMarketplace.price)}'
                                        : (recentHousing != null
                                            ? '₦${NumberFormat("#,##0").format(recentHousing.rentAmount)} / ${recentHousing.rentPeriod}'
                                            : '₦120,000 / session'),
                                    photoUrl: (recentMarketplace?.photos.isNotEmpty ?? false)
                                        ? recentMarketplace!.photos.first
                                        : ((recentHousing?.photos.isNotEmpty ?? false)
                                            ? recentHousing!.photos.first
                                            : null),
                                    fallbackAsset: 'assets/images/1.jpg',
                                    isDark: isDark,
                                    plaza: plaza,
                                    onTap: () {
                                      if (recentMarketplace != null) {
                                        context.push('/marketplace/${recentMarketplace.id}');
                                      } else if (recentHousing != null) {
                                        context.push('/listing/${recentHousing.id}');
                                      }
                                    },
                                  ),
                                ),
                                Container(
                                  height: 80,
                                  width: 1,
                                  margin: const EdgeInsets.symmetric(horizontal: 10),
                                  color: isDark ? Colors.white12 : const Color(0xFFE9E1D5),
                                ),
                                // Saved hostel tile
                                Expanded(
                                  child: _buildActivityItem(
                                    context: context,
                                    label: 'Saved hostel',
                                    title: favorites.isNotEmpty ? 'Green View Hostel' : 'Green View Hostel',
                                    badgeText: 'Saved',
                                    badgeColor: plaza.accent,
                                    priceText: '₦95,000 / session',
                                    photoUrl: null,
                                    fallbackAsset: 'assets/images/placeholder.jpg',
                                    isDark: isDark,
                                    plaza: plaza,
                                    onTap: () => context.push('/saved'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // ── Menu List Tiles ──
                      _buildProfileMenuTile(
                        icon: Icons.storefront_outlined,
                        title: 'My listings',
                        isDark: isDark,
                        plaza: plaza,
                        onTap: () => _tabController.animateTo(0),
                      ),
                      const SizedBox(height: 10),
                      _buildProfileMenuTile(
                        icon: Icons.favorite_border_rounded,
                        title: 'Saved items',
                        isDark: isDark,
                        plaza: plaza,
                        onTap: () => context.push('/saved'),
                      ),
                      const SizedBox(height: 10),
                      _buildProfileMenuTile(
                        icon: Icons.verified_user_outlined,
                        title: 'Verification',
                        isDark: isDark,
                        plaza: plaza,
                        onTap: () => context.push('/verify'),
                      ),
                      const SizedBox(height: 10),
                      _buildProfileMenuTile(
                        icon: Icons.settings_outlined,
                        title: 'Settings',
                        isDark: isDark,
                        plaza: plaza,
                        onTap: () => context.push('/profile-settings'),
                      ),
                      const SizedBox(height: 10),
                      _buildProfileMenuTile(
                        icon: Icons.help_outline_rounded,
                        title: 'Help & support',
                        isDark: isDark,
                        plaza: plaza,
                        onTap: () => context.push('/help-support'),
                      ),
                      const SizedBox(height: 20),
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
                  indicatorColor: profile.role == 'landlord' ? AppColors.success : plaza.accent,
                  indicatorWeight: 3,
                  labelColor: profile.role == 'landlord' ? AppColors.success : plaza.accent,
                  unselectedLabelColor: isDark ? Colors.white54 : Colors.black54,
                  tabs: [
                    Tab(
                      icon: Icon(profile.role == 'landlord' ? Icons.apartment_rounded : Icons.grid_view_rounded, size: 20),
                      text: profile.role == 'landlord' ? 'Listings' : 'My Shop',
                    ),
                    const Tab(
                      icon: Icon(Icons.bookmark_rounded, size: 20),
                      text: 'Saved Vault',
                    ),
                    Tab(
                      icon: const Icon(Icons.star_rounded, size: 20),
                      text: profile.role == 'landlord' ? 'Tenant Reviews' : 'Reviews',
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

            // Tab 2: Saved Vault
            _buildSavedVaultTab(context, isDark),

            // Tab 3: Reviews
            _buildReviewsTab(context, reviewsAsync, isDark),
          ],
        ),
      ),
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
          padding: const EdgeInsets.all(AppSpacing.xxxl),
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
                                child: const Center(child: Icon(Icons.apartment_rounded, color: AppColors.success, size: 36)),
                              ),
                        if (isRented)
                          Positioned(
                            top: 8,
                            left: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.error,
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
                        Text('₦${lodge.rentAmount}/${lodge.rentPeriod}', style: TextStyle(color: isRented ? Colors.grey : AppColors.success, fontWeight: FontWeight.w900, fontSize: 13)),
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
              padding: const EdgeInsets.all(AppSpacing.xxxl),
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
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Consumer(builder: (context, ref, _) {
                    final reviewerAsync = ref.watch(userProfileByIdProvider(rev.reviewerId));
                    return reviewerAsync.when(
                      data: (reviewer) => Row(
                        children: [
                          CircleAvatar(
                            radius: 12,
                            backgroundImage: reviewer?.avatarUrl != null ? CachedNetworkImageProvider(CloudinaryUrl.avatar(reviewer!.avatarUrl!)) : null,
                            child: reviewer?.avatarUrl == null ? const Icon(Icons.person, size: 12) : null,
                          ),
                          const SizedBox(width: 8),
                          Text(reviewer?.fullName ?? 'Student', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                          const Spacer(),
                          // Keep the existing date text here
                          Text(DateFormat.yMMMd().format(rev.createdAt), style: TextStyle(color: plaza.textSecondary, fontSize: 11)),
                        ],
                      ),
                      loading: () => const SizedBox.shrink(),
                      error: (error, stack) => const SizedBox.shrink(),
                    );
                  }),
                  const SizedBox(height: 8),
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
                  if (rev.comment != null && rev.comment!.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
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

  // ── TAB 2: SAVED VAULT ──
  Widget _buildSavedVaultTab(BuildContext context, bool isDark) {
    final plaza = context.plaza;
    final favoritesAsync = ref.watch(userFavoritesProvider);

    return favoritesAsync.when(
      data: (favorites) {
        if (favorites.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.bookmark_border_rounded, size: 48, color: plaza.textSecondary),
                const SizedBox(height: 12),
                Text(
                  'No saved items yet',
                  style: TextStyle(fontWeight: FontWeight.bold, color: plaza.textSecondary),
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    'Bookmark hostels, marketplace items, and notes to access them here.',
                    style: TextStyle(fontSize: 12, color: plaza.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => context.push('/saved'),
                  icon: const Icon(Icons.folder_special_rounded, size: 16),
                  label: const Text('Open Campus Vault'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: plaza.accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          );
        }

        return ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${favorites.length} Saved Items',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                ),
                TextButton.icon(
                  onPressed: () => context.push('/saved'),
                  icon: const Icon(Icons.open_in_new_rounded, size: 14),
                  label: const Text('Full Vault', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...favorites.map((fav) => _buildEmbeddedFavItem(context, fav, isDark)),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }

  Widget _buildEmbeddedFavItem(BuildContext context, FavoriteListing fav, bool isDark) {
    final plaza = context.plaza;
    return Consumer(
      builder: (context, ref, _) {
        final detailAsync = ref.watch(favoriteDetailProvider(fav));
        return detailAsync.when(
          data: (item) {
            if (item.isEmpty) return const SizedBox.shrink();
            final title = item['title'] as String? ?? 'Saved Item';
            final price = item['price'] as int? ?? 0;
            final isHousing = fav.listingType == 'housing';

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 44,
                    height: 44,
                    color: plaza.accent.withValues(alpha: 0.12),
                    child: item['photo'] != null
                        ? CachedNetworkImage(
                            imageUrl: CloudinaryUrl.thumbnail(item['photo'] as String),
                            fit: BoxFit.cover,
                          )
                        : Icon(
                            isHousing ? Icons.apartment_rounded : Icons.storefront_rounded,
                            color: plaza.accent,
                            size: 22,
                          ),
                  ),
                ),
                title: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '₦${NumberFormat("#,##0").format(price)}${isHousing ? " / yr" : ""}',
                  style: TextStyle(color: plaza.accent, fontWeight: FontWeight.w800, fontSize: 12),
                ),
                trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
                onTap: () {
                  HapticFeedback.lightImpact();
                  if (isHousing) {
                    context.push('/listing/${fav.listingId}');
                  } else {
                    context.push('/marketplace/${fav.listingId}');
                  }
                },
              ),
            );
          },
          loading: () => const SizedBox.shrink(),
          error: (_, _) => const SizedBox.shrink(),
        );
      },
    );
  }

  // ── Stat Item Widget ──
  Widget _buildStatItem({
    required String count,
    required String label,
    required bool isDark,
    required dynamic plaza,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Column(
        children: [
          Text(
            count,
            style: GoogleFonts.instrumentSerif(
              fontSize: 26,
              fontWeight: FontWeight.normal,
              color: isDark ? Colors.white : const Color(0xFF1C1917),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: plaza.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // ── Activity Item Widget ──
  Widget _buildActivityItem({
    required BuildContext context,
    required String label,
    required String title,
    required String badgeText,
    required Color badgeColor,
    required String priceText,
    required String? photoUrl,
    required String fallbackAsset,
    required bool isDark,
    required dynamic plaza,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: plaza.accent,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 54,
                  height: 54,
                  child: photoUrl != null
                      ? CachedNetworkImage(
                          imageUrl: CloudinaryUrl.thumbnail(photoUrl),
                          fit: BoxFit.cover,
                          errorWidget: (context, url, error) => Image.asset(
                            fallbackAsset,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) => Container(color: plaza.accent.withValues(alpha: 0.1)),
                          ),
                        )
                      : Image.asset(
                          fallbackAsset,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Container(
                            color: plaza.accent.withValues(alpha: 0.1),
                            child: Icon(Icons.apartment_rounded, color: plaza.accent, size: 24),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        height: 1.2,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        badgeText,
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: badgeColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      priceText,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: plaza.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Profile Menu List Tile ──
  Widget _buildProfileMenuTile({
    required IconData icon,
    required String title,
    required bool isDark,
    required dynamic plaza,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF161514) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? Colors.white10 : const Color(0xFFE9E1D5),
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 22, color: plaza.accent),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 18, color: plaza.textSecondary),
            ],
          ),
        ),
      ),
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
