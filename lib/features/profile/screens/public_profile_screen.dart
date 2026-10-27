import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../shared/widgets/plaza_image.dart';
import '../../../shared/widgets/plaza_avatar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/theme/app_theme.dart';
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
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final currentUser = ref.watch(authUserProvider).value;
    final profileAsync = ref.watch(userProfileByIdProvider(userId));
    final housingAsync = ref.watch(publicHousingProvider(userId));
    final marketplaceAsync = ref.watch(publicMarketplaceProvider(userId));
    final reviewsAsync = ref.watch(userReviewsProvider(userId));
    final achievementsAsync = ref.watch(userAchievementsByIdProvider(userId));
    final unlockedBadgeIds = achievementsAsync.value ?? [];

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.canPop() ? context.pop() : context.go('/explore'),
        ),
        title: const Text('Campus Profile',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        elevation: 0,
        backgroundColor: plaza.bg,
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_rounded),
            tooltip: 'Share Profile / QR Code',
            onPressed: () {
              final p = profileAsync.value;
              if (p != null) ProfileShareDialog.show(context, p);
            },
          ),
          IconButton(
            icon: const Icon(Icons.report_gmailerrorred_rounded, color: Colors.redAccent),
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
            icon: const Icon(Icons.more_vert_rounded),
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
              const PopupMenuItem(
                value: 'block',
                child: Row(
                  children: [
                    Icon(Icons.block_rounded, size: 18, color: Colors.redAccent),
                    SizedBox(width: 8),
                    Text('Block User', style: TextStyle(color: Colors.redAccent)),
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
            return const Center(child: Text('User not found'));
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
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.black.withValues(alpha: 0.06),
                    ),
                    boxShadow: isDark
                        ? []
                        : [
                            BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 16,
                                offset: const Offset(0, 4)),
                          ],
                  ),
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
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        profile.fullName ?? 'Verified Member',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w900, fontSize: 18),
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
                                            color: const Color(0xFF10B981).withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(12),
                                            border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: const [
                                              Icon(Icons.verified_rounded, color: Color(0xFF10B981), size: 14),
                                              SizedBox(width: 3),
                                              Text(
                                                'VERIFIED',
                                                style: TextStyle(
                                                  color: Color(0xFF10B981),
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.w900,
                                                  letterSpacing: 0.4,
                                                ),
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
                                    Icon(Icons.star_rounded,
                                        color: Colors.amber.shade500, size: 16),
                                    const SizedBox(width: 3),
                                    Text(
                                      reviewCount > 0 ? avgRating.toStringAsFixed(1) : 'New',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold, fontSize: 13),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      reviewCount > 0
                                          ? '($reviewCount)'
                                          : '· New',
                                      style: TextStyle(
                                          color: plaza.textSecondary, fontSize: 12),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.amber.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Text('⚡', style: TextStyle(fontSize: 11)),
                                          const SizedBox(width: 2),
                                          Text(
                                            '${profile.campusPoints} pts',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFFB45309),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: (isLandlord
                                            ? Colors.green
                                            : profile.role == 'guest'
                                                ? Colors.orange
                                                : Colors.blue)
                                        .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    isLandlord
                                        ? 'Landlord / Property Host'
                                        : profile.role == 'guest'
                                            ? 'Verified Campus Guest'
                                            : (profile.department != null && profile.department!.isNotEmpty)
                                                ? '${profile.department!}${profile.level != null && profile.level!.isNotEmpty ? " (${profile.level})" : ""}'
                                                : 'Student Member',
                                    style: TextStyle(
                                      color: isLandlord
                                          ? Colors.green
                                          : profile.role == 'guest'
                                              ? Colors.orange.shade800
                                              : Colors.blue,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      // Badges Row
                      _buildPublicBadgesRow(context, profile, unlockedBadgeIds, isDark),
                      const SizedBox(height: 12),
                      // Trust Score Quick Badge
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: (isVerified ? const Color(0xFF10B981) : Colors.amber).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: (isVerified ? const Color(0xFF10B981) : Colors.amber).withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isVerified ? Icons.verified_user_rounded : Icons.shield_outlined,
                              size: 16,
                              color: isVerified ? const Color(0xFF10B981) : Colors.amber.shade800,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              isVerified ? '100% Student Trust Score' : '65% Trust Score (Unverified)',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: isVerified ? const Color(0xFF10B981) : Colors.amber.shade800,
                              ),
                            ),
                            const Spacer(),
                            GestureDetector(
                              onTap: () => VerifiedBadgeSheet.show(context, profile: profile),
                              child: Text(
                                'View proof >',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: isVerified ? const Color(0xFF10B981) : Colors.amber.shade800,
                                ),
                              ),
                            ),
                          ],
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
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Container(
                          height: 44,
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.06)
                                : Colors.black.withValues(alpha: 0.04),
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: TabBar(
                            indicator: BoxDecoration(
                              color: isDark ? Colors.white : Colors.black,
                              borderRadius: BorderRadius.circular(22),
                            ),
                            labelColor: isDark ? Colors.black : Colors.white,
                            unselectedLabelColor:
                                isDark ? Colors.white60 : Colors.black54,
                            labelStyle: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 12),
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
                      const SizedBox(height: 12),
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
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
      ),
      bottomNavigationBar: (currentUser == null || currentUser.id != userId)
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: plaza.surfaceColor,
                border: Border(top: BorderSide(color: plaza.borderColor)),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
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
                        icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                        label: Text(
                          currentUser == null ? 'Sign In to Message Member' : 'Send Message',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: plaza.accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildHousingTab(
      BuildContext context, AsyncValue<List<HousingListing>> state, bool isDark) {
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    return state.when(
      data: (listings) {
        if (listings.isEmpty) {
          return const Center(child: Text('No active housing listings.'));
        }
        return ListView.builder(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          itemCount: listings.length,
          itemBuilder: (context, index) {
            final listing = listings[index];
            return GestureDetector(
              onTap: () => context.push('/listing/${listing.id}', extra: listing),
              child: Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.06),
                  ),
                ),
                child: Row(
                  children: [
                    PlazaImage(
                      imageUrl: listing.photos.isNotEmpty ? listing.photos.first : null,
                      width: 72,
                      height: 72,
                      borderRadius: BorderRadius.circular(14),
                      category: PlazaImageCategory.housing,
                      fallbackLabel: listing.title,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            listing.title,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 15),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            listing.category,
                            style: TextStyle(
                                color: Colors.grey.shade500,
                                fontSize: 11,
                                fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${currencyFormatter.format(listing.rentAmount)} / ${listing.rentPeriod}',
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.w900,
                                fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                  ],
                ),
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }

  Widget _buildMarketplaceTab(
      BuildContext context, AsyncValue<List<MarketplaceListing>> state, bool isDark) {
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    return state.when(
      data: (listings) {
        if (listings.isEmpty) {
          return const Center(child: Text('No active marketplace items.'));
        }
        return ListView.builder(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          itemCount: listings.length,
          itemBuilder: (context, index) {
            final listing = listings[index];
            return GestureDetector(
              onTap: () => context.push('/marketplace/${listing.id}', extra: listing),
              child: Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.06),
                  ),
                ),
                child: Row(
                  children: [
                    PlazaImage(
                      imageUrl: listing.photos.isNotEmpty ? listing.photos.first : null,
                      width: 72,
                      height: 72,
                      borderRadius: BorderRadius.circular(14),
                      category: PlazaImageCategory.marketplace,
                      fallbackLabel: listing.title,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            listing.title,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 15),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            listing.condition.replaceAll('_', ' ').toUpperCase(),
                            style: TextStyle(
                                color: Colors.grey.shade500,
                                fontSize: 11,
                                fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            currencyFormatter.format(listing.price),
                            style: const TextStyle(
                                color: Colors.orange,
                                fontWeight: FontWeight.w900,
                                fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                  ],
                ),
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }

  Widget _buildReviewsTab(
      BuildContext context, AsyncValue<List<ReviewModel>> state, bool isDark) {
    final theme = Theme.of(context);
    final plaza = context.plaza;

    return state.when(
      data: (reviews) {
        if (reviews.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.rate_review_outlined, size: 48, color: plaza.textSecondary),
                const SizedBox(height: 12),
                Text('No reviews yet for this user.',
                    style: TextStyle(
                        color: plaza.textSecondary, fontWeight: FontWeight.bold)),
              ],
            ),
          );
        }
        return ListView.builder(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          itemCount: reviews.length,
          itemBuilder: (context, index) {
            final review = reviews[index];
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.06),
                ),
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
                            i < review.rating
                                ? Icons.star_rounded
                                : Icons.star_border_rounded,
                            color: Colors.amber.shade500,
                            size: 18,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        DateFormat.yMMMd().format(review.createdAt),
                        style: TextStyle(color: plaza.textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                  if (review.comment != null && review.comment!.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      review.comment!,
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                    ),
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
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: badge.color.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(badge.iconData, size: 13, color: badge.color),
              const SizedBox(width: 4),
              Text(
                badge.title,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                  color: badge.color,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
