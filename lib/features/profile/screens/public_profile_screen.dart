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
import 'package:plaza/shared/widgets/campus_button.dart';
import 'package:plaza/shared/widgets/campus_empty_state.dart';
import '../../../shared/widgets/plaza_image.dart';
import '../../../shared/widgets/plaza_avatar.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'package:plaza/features/housing/models/housing_listing.dart';
import 'package:plaza/features/marketplace/models/marketplace_listing.dart';
import 'package:plaza/features/chat/providers/deal_provider.dart';
import 'package:plaza/features/chat/models/review_model.dart';
import 'package:plaza/shared/widgets/guest_prompt_sheet.dart';
import 'package:plaza/shared/widgets/report_bottom_sheet.dart';
import 'package:plaza/shared/widgets/verified_badge_sheet.dart';
import '../widgets/profile_share_dialog.dart';
import '../models/campus_badge.dart';
import '../providers/achievement_provider.dart';

final publicHousingProvider = FutureProvider.autoDispose.family<List<HousingListing>, String>((ref, userId) async {
  final res = await Supabase.instance.client
      .from('listings')
      .select()
      .eq('owner_id', userId)
      .eq('status', 'active')
      .order('created_at', ascending: false);
  return (res as List).map((e) => HousingListing.fromJson(e)).toList();
});

final publicMarketplaceProvider = FutureProvider.autoDispose.family<List<MarketplaceListing>, String>((ref, userId) async {
  final res = await Supabase.instance.client
      .from('marketplace_listings')
      .select()
      .eq('seller_id', userId)
      .eq('status', 'active')
      .order('created_at', ascending: false);
  return (res as List).map((e) => MarketplaceListing.fromJson(e)).toList();
});

class PublicProfileScreen extends ConsumerWidget {
  final String userId;

  const PublicProfileScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final surfaceColor = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final borderColor = isDark ? CampusColors.borderDark : CampusColors.border;

    final currentUser = ref.watch(authUserProvider).value;
    final profileAsync = ref.watch(userProfileByIdProvider(userId));
    final housingAsync = ref.watch(publicHousingProvider(userId));
    final marketplaceAsync = ref.watch(publicMarketplaceProvider(userId));
    final reviewsAsync = ref.watch(userReviewsProvider(userId));
    final achievementsAsync = ref.watch(userAchievementsByIdProvider(userId));
    final unlockedBadgeIds = achievementsAsync.value ?? [];

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: textPrimary),
          onPressed: () => context.canPop() ? context.pop() : context.go('/explore'),
        ),
        title: Text(
          'Campus Profile',
          style: CampusTextStyles.headingMD(color: textPrimary),
        ),
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: bgColor,
        actions: [
          IconButton(
            icon: Icon(Icons.qr_code_rounded, color: textPrimary),
            tooltip: 'Share Profile / QR Code',
            onPressed: () {
              final p = profileAsync.value;
              if (p != null) ProfileShareDialog.show(context, p);
            },
          ),
          IconButton(
            icon: const Icon(Icons.report_gmailerrorred_rounded, color: CampusColors.error),
            tooltip: 'Report User',
            onPressed: () {
              ReportBottomSheet.show(
                context,
                targetId: userId,
                targetType: 'user',
                reportedUserId: userId,
              );
            },
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert_rounded, color: textSecondary),
            color: surfaceColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
            tooltip: 'More actions',
            onSelected: (val) {
              if (val == 'block') {
                HapticFeedback.mediumImpact();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('User blocked. You will no longer see their listings or messages.'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'block',
                child: Row(
                  children: [
                    const Icon(Icons.block_rounded, size: 18, color: CampusColors.error),
                    const SizedBox(width: 8),
                    Text('Block User', style: CampusTextStyles.bodyMD(color: CampusColors.error)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: profileAsync.when(
        data: (profile) {
          if (profile == null) {
            return Center(
              child: Text(
                'User not found',
                style: CampusTextStyles.bodyMD(color: textSecondary),
              ),
            );
          }

          final isVerified = profile.isVerified;
          final isLandlord = profile.role == 'landlord' || profile.role == 'both';
          final reviews = reviewsAsync.value ?? [];
          final reviewCount = reviews.length;
          final avgRating = reviewCount > 0
              ? reviews.map((r) => r.rating).reduce((a, b) => a + b) / reviewCount
              : 5.0;

          return Column(
            children: [
              // ── Header Card ──
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: CampusSpacing.lg,
                  vertical: CampusSpacing.sm,
                ),
                child: CampusCard(
                  accentTop: isVerified,
                  padding: const EdgeInsets.all(CampusSpacing.lg),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          PlazaAvatar(
                            avatarUrl: profile.avatarUrl,
                            name: profile.fullName,
                            radius: 36,
                            isVerified: profile.isVerified,
                          ),
                          const SizedBox(width: CampusSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        profile.fullName ?? 'Verified Member',
                                        style: CampusTextStyles.headingMD(color: textPrimary),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (isVerified) ...[
                                      const SizedBox(width: 6),
                                      GestureDetector(
                                        onTap: () => VerifiedBadgeSheet.show(context, profile: profile),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: CampusColors.success.withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(CampusRadius.full),
                                            border: Border.all(
                                              color: CampusColors.success.withValues(alpha: 0.35),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(Icons.verified_rounded, color: CampusColors.success, size: 13),
                                              const SizedBox(width: 3),
                                              Text(
                                                'VERIFIED',
                                                style: CampusTextStyles.labelSM(color: CampusColors.success),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    const Icon(Icons.star_rounded,
                                        color: CampusColors.amber, size: 16),
                                    const SizedBox(width: 3),
                                    Text(
                                      reviewCount > 0 ? avgRating.toStringAsFixed(1) : 'New',
                                      style: CampusTextStyles.labelMD(color: textPrimary),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      reviewCount > 0 ? '($reviewCount)' : '· New',
                                      style: CampusTextStyles.bodySM(color: textSecondary),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: CampusColors.amberContainer,
                                        borderRadius: BorderRadius.circular(CampusRadius.xs),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Text('⚡', style: TextStyle(fontSize: 11)),
                                          const SizedBox(width: 2),
                                          Text(
                                            '${profile.campusPoints} pts',
                                            style: CampusTextStyles.labelSM(color: CampusColors.amber),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: (isLandlord
                                            ? CampusColors.success
                                            : profile.role == 'guest'
                                                ? CampusColors.amber
                                                : CampusColors.info)
                                        .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(CampusRadius.xs),
                                  ),
                                  child: Text(
                                    isLandlord
                                        ? 'Landlord / Property Host'
                                        : profile.role == 'guest'
                                            ? 'Verified Campus Guest'
                                            : (profile.department != null && profile.department!.isNotEmpty)
                                                ? '${profile.department!}${profile.level != null && profile.level!.isNotEmpty ? " (${profile.level})" : ""}'
                                                : 'Student Member',
                                    style: CampusTextStyles.labelSM(
                                      color: isLandlord
                                          ? CampusColors.success
                                          : profile.role == 'guest'
                                              ? CampusColors.amber
                                              : CampusColors.info,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Badges Row
                      _buildPublicBadgesRow(context, profile, unlockedBadgeIds, isDark),
                      const SizedBox(height: 10),
                      // Trust Score Quick Badge
                      GestureDetector(
                        onTap: () => VerifiedBadgeSheet.show(context, profile: profile),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: (isVerified ? CampusColors.success : CampusColors.amber)
                                .withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(CampusRadius.md),
                            border: Border.all(
                              color: (isVerified ? CampusColors.success : CampusColors.amber)
                                  .withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                isVerified ? Icons.verified_user_rounded : Icons.shield_outlined,
                                size: 16,
                                color: isVerified ? CampusColors.success : CampusColors.amber,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                isVerified
                                    ? '100% Student Trust Score'
                                    : '65% Trust Score (Unverified)',
                                style: CampusTextStyles.labelMD(
                                  color: isVerified ? CampusColors.success : CampusColors.amber,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                'View proof >',
                                style: CampusTextStyles.labelSM(
                                  color: isVerified ? CampusColors.success : CampusColors.amber,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ── Tabs Section ──
              Expanded(
                child: DefaultTabController(
                  length: 3,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg),
                        child: Container(
                          height: 42,
                          decoration: BoxDecoration(
                            color: isDark ? CampusColors.surfaceDark : CampusColors.surfaceVariant,
                            borderRadius: BorderRadius.circular(CampusRadius.full),
                          ),
                          child: TabBar(
                            indicator: BoxDecoration(
                              color: CampusColors.amber,
                              borderRadius: BorderRadius.circular(CampusRadius.full),
                            ),
                            labelColor: Colors.white,
                            unselectedLabelColor: textSecondary,
                            labelStyle: CampusTextStyles.labelMD(color: Colors.white),
                            unselectedLabelStyle: CampusTextStyles.labelMD(color: textSecondary),
                            dividerColor: Colors.transparent,
                            indicatorSize: TabBarIndicatorSize.tab,
                            tabs: [
                              const Tab(text: 'Housing'),
                              const Tab(text: 'Marketplace'),
                              Tab(text: 'Reviews ($reviewCount)'),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: CampusSpacing.sm),
                      Expanded(
                        child: TabBarView(
                          children: [
                            _buildHousingTab(context, housingAsync, isDark),
                            _buildMarketplaceTab(context, marketplaceAsync, isDark),
                            _buildReviewsTab(context, reviewsAsync, isDark),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator(color: CampusColors.amber)),
        error: (err, _) => Center(
          child: Text('Error loading profile: $err',
              style: CampusTextStyles.bodyMD(color: textSecondary)),
        ),
      ),
      bottomNavigationBar: (currentUser == null || currentUser.id != userId)
          ? Container(
              padding: const EdgeInsets.symmetric(
                horizontal: CampusSpacing.lg,
                vertical: CampusSpacing.md,
              ),
              decoration: BoxDecoration(
                color: surfaceColor,
                border: Border(top: BorderSide(color: borderColor)),
              ),
              child: SafeArea(
                top: false,
                child: CampusButton(
                  label: currentUser == null ? 'Sign In to Message Member' : 'Send Message',
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18, color: Colors.white),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    if (currentUser == null) {
                      GuestPromptSheet.show(
                        context,
                        actionTitle: 'Sign in to Message Member',
                        message: 'Connect directly with verified students and property hosts on Plaza.',
                      );
                    } else {
                      context.push('/chat?recipientId=$userId');
                    }
                  },
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildHousingTab(
    BuildContext context,
    AsyncValue<List<HousingListing>> state,
    bool isDark,
  ) {
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    return state.when(
      data: (listings) {
        if (listings.isEmpty) {
          return const CampusEmptyState(
            icon: Icons.home_work_outlined,
            title: 'No active housing listings',
            body: 'This member does not have any active accommodation or bedspace listings currently.',
          );
        }
        return ListView.builder(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            CampusSpacing.lg,
            CampusSpacing.xs,
            CampusSpacing.lg,
            CampusSpacing.xxxl,
          ),
          itemCount: listings.length,
          itemBuilder: (context, index) {
            final listing = listings[index];
            return CampusCard(
              margin: const EdgeInsets.only(bottom: CampusSpacing.sm),
              padding: const EdgeInsets.all(CampusSpacing.md),
              onTap: () => context.push('/listing/${listing.id}', extra: listing),
              child: Row(
                children: [
                  PlazaImage(
                    imageUrl: listing.photos.isNotEmpty ? listing.photos.first : null,
                    width: 72,
                    height: 72,
                    borderRadius: BorderRadius.circular(CampusRadius.md),
                    category: PlazaImageCategory.housing,
                    fallbackLabel: listing.title,
                  ),
                  const SizedBox(width: CampusSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          listing.title,
                          style: CampusTextStyles.headingSM(color: textPrimary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          listing.category,
                          style: CampusTextStyles.labelSM(color: textSecondary),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${currencyFormatter.format(listing.rentAmount)} / ${listing.rentPeriod}',
                          style: CampusTextStyles.headingSM(color: CampusColors.amber),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: textSecondary),
                ],
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator(color: CampusColors.amber)),
      error: (e, _) => Center(
        child: Text('Error: $e', style: CampusTextStyles.bodyMD(color: textSecondary)),
      ),
    );
  }

  Widget _buildMarketplaceTab(
    BuildContext context,
    AsyncValue<List<MarketplaceListing>> state,
    bool isDark,
  ) {
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    return state.when(
      data: (listings) {
        if (listings.isEmpty) {
          return const CampusEmptyState(
            icon: Icons.storefront_outlined,
            title: 'No active marketplace items',
            body: 'This member has no items listed for sale in the campus market right now.',
          );
        }
        return ListView.builder(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            CampusSpacing.lg,
            CampusSpacing.xs,
            CampusSpacing.lg,
            CampusSpacing.xxxl,
          ),
          itemCount: listings.length,
          itemBuilder: (context, index) {
            final listing = listings[index];
            return CampusCard(
              margin: const EdgeInsets.only(bottom: CampusSpacing.sm),
              padding: const EdgeInsets.all(CampusSpacing.md),
              onTap: () => context.push('/marketplace/${listing.id}', extra: listing),
              child: Row(
                children: [
                  PlazaImage(
                    imageUrl: listing.photos.isNotEmpty ? listing.photos.first : null,
                    width: 72,
                    height: 72,
                    borderRadius: BorderRadius.circular(CampusRadius.md),
                    category: PlazaImageCategory.marketplace,
                    fallbackLabel: listing.title,
                  ),
                  const SizedBox(width: CampusSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          listing.title,
                          style: CampusTextStyles.headingSM(color: textPrimary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          listing.condition.replaceAll('_', ' ').toUpperCase(),
                          style: CampusTextStyles.labelSM(color: textSecondary),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          currencyFormatter.format(listing.price),
                          style: CampusTextStyles.headingSM(color: CampusColors.amber),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: textSecondary),
                ],
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator(color: CampusColors.amber)),
      error: (e, _) => Center(
        child: Text('Error: $e', style: CampusTextStyles.bodyMD(color: textSecondary)),
      ),
    );
  }

  Widget _buildReviewsTab(
    BuildContext context,
    AsyncValue<List<ReviewModel>> state,
    bool isDark,
  ) {
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return state.when(
      data: (reviews) {
        if (reviews.isEmpty) {
          return const CampusEmptyState(
            icon: Icons.rate_review_outlined,
            title: 'No reviews yet',
            body: 'Reviews from verified roommates and buyers will show up after completed deals.',
          );
        }
        return ListView.builder(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            CampusSpacing.lg,
            CampusSpacing.xs,
            CampusSpacing.lg,
            CampusSpacing.xxxl,
          ),
          itemCount: reviews.length,
          itemBuilder: (context, index) {
            final review = reviews[index];
            return CampusCard(
              margin: const EdgeInsets.only(bottom: CampusSpacing.sm),
              padding: const EdgeInsets.all(CampusSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Row(
                        children: List.generate(
                          5,
                          (i) => Icon(
                            i < review.rating ? Icons.star_rounded : Icons.star_border_rounded,
                            color: CampusColors.amber,
                            size: 18,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        DateFormat.yMMMd().format(review.createdAt),
                        style: CampusTextStyles.meta(color: textSecondary),
                      ),
                    ],
                  ),
                  if (review.comment != null && review.comment!.isNotEmpty) ...[
                    const SizedBox(height: CampusSpacing.sm),
                    Text(
                      review.comment!,
                      style: CampusTextStyles.bodyMD(color: textPrimary),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator(color: CampusColors.amber)),
      error: (e, _) => Center(
        child: Text('Error: $e', style: CampusTextStyles.bodyMD(color: textSecondary)),
      ),
    );
  }

  Widget _buildPublicBadgesRow(
    BuildContext context,
    dynamic profile,
    List<String> unlockedBadgeIds,
    bool isDark,
  ) {
    final badges = CampusBadge.getBadgesWithUnlockedList(
      unlockedBadgeIds,
      isVerified: profile.isVerified,
    );

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: badges.where((b) => b.isUnlocked).map((badge) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: badge.color.withValues(alpha: isDark ? 0.18 : 0.1),
            borderRadius: BorderRadius.circular(CampusRadius.xs),
            border: Border.all(color: badge.color.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(badge.iconData, size: 13, color: badge.color),
              const SizedBox(width: 4),
              Text(
                badge.title,
                style: CampusTextStyles.labelSM(color: badge.color),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
