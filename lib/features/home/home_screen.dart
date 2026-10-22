import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/utils/cloudinary_url_helper.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:google_fonts/google_fonts.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/theme/app_colors.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'package:plaza/features/auth/models/user_profile.dart';
import 'package:plaza/features/chat/providers/chat_provider.dart';

import '../housing/providers/housing_provider.dart';
import '../housing/models/housing_listing.dart';
import '../marketplace/providers/marketplace_provider.dart';
import '../marketplace/models/marketplace_listing.dart';
import '../favorites/providers/favorites_provider.dart';
import '../notifications/providers/notification_provider.dart';
import '../../core/providers/campus_provider.dart';
import '../../shared/widgets/campus_switcher_sheet.dart';
import 'package:animate_do/animate_do.dart';
import 'widgets/campus_announcement_banner.dart';
import '../../shared/widgets/plaza_error_view.dart';
import '../../shared/widgets/plaza_section_header.dart';
import '../../shared/widgets/plaza_skeleton.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _isNavigatingToExplore = false;
  double _pullUpProgress = 0.0;
  DateTime? _lastTriggerTime;

  bool _handleScrollNotification(ScrollNotification notification) {
    if (_isNavigatingToExplore || !mounted) return false;

    final metrics = notification.metrics;
    final isAtBottom = metrics.extentAfter <= 1.0;

    if (isAtBottom) {
      if (notification is OverscrollNotification && notification.overscroll > 0) {
        final delta = notification.overscroll;
        final newProgress = (_pullUpProgress + (delta / 80.0)).clamp(0.0, 1.0);
        if (newProgress != _pullUpProgress) {
          setState(() {
            _pullUpProgress = newProgress;
          });
        }
        if (_pullUpProgress >= 1.0) {
          _triggerExploreTransition();
        }
      } else if (notification is ScrollUpdateNotification &&
          notification.scrollDelta != null &&
          notification.scrollDelta! > 0) {
        final delta = notification.scrollDelta!;
        final newProgress = (_pullUpProgress + (delta / 60.0)).clamp(0.0, 1.0);
        if (newProgress != _pullUpProgress) {
          setState(() {
            _pullUpProgress = newProgress;
          });
        }
        if (_pullUpProgress >= 1.0) {
          _triggerExploreTransition();
        }
      } else if (notification is ScrollEndNotification) {
        if (_pullUpProgress >= 0.6) {
          _triggerExploreTransition();
        } else if (_pullUpProgress > 0) {
          setState(() {
            _pullUpProgress = 0.0;
          });
        }
      }
    } else {
      if (_pullUpProgress > 0) {
        setState(() {
          _pullUpProgress = 0.0;
        });
      }
    }
    return false;
  }

  void _triggerExploreTransition() {
    if (_isNavigatingToExplore || !mounted) return;
    final now = DateTime.now();
    if (_lastTriggerTime != null &&
        now.difference(_lastTriggerTime!) < const Duration(seconds: 2)) {
      return;
    }
    _lastTriggerTime = now;
    _isNavigatingToExplore = true;
    HapticFeedback.mediumImpact();

    context.go('/explore');

    Future.delayed(const Duration(milliseconds: 1200), () {
      if (mounted) {
        setState(() {
          _isNavigatingToExplore = false;
          _pullUpProgress = 0.0;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final profile = ref.watch(userProfileProvider).value;

    final housingAsync = ref.watch(featuredHousingProvider);
    final marketAsync = ref.watch(trendingMarketplaceProvider);

    return Scaffold(
      backgroundColor: plaza.bg,
      body: NotificationListener<ScrollNotification>(
        onNotification: _handleScrollNotification,
        child: RefreshIndicator(
          color: plaza.accent,
          onRefresh: () async {
            ref.read(featuredHousingProvider.notifier).refresh();
            ref.read(trendingMarketplaceProvider.notifier).refresh();
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
            // ── 1. Compact Personalized App Bar ──
            SliverAppBar(
              floating: true,
              pinned: true,
              backgroundColor: plaza.bg,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              automaticallyImplyLeading: false,
              titleSpacing: AppSpacing.lg,
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Good ${DateTime.now().hour < 12 ? 'morning' : DateTime.now().hour < 17 ? 'afternoon' : 'evening'}${profile?.fullName != null ? ', ${(profile!.fullName ?? '').split(' ')[0]}' : ''}',
                    style: GoogleFonts.dmSerifDisplay(
                      fontSize: 22,
                      fontWeight: FontWeight.w400,
                      color: isDark ? Colors.white : const Color(0xFF1E1E1E),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Consumer(
                    builder: (context, ref, _) {
                      final activeCampus = ref.watch(activeCampusProvider);
                      return InkWell(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          CampusSwitcherSheet.show(context);
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.location_on_rounded, size: 13, color: plaza.accent),
                              const SizedBox(width: 3),
                              Text(
                                activeCampus.shortName,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: plaza.accent,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(Icons.keyboard_arrow_down_rounded, size: 15, color: plaza.accent),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
              actions: [
                Consumer(
                  builder: (context, ref, child) {
                    final unreadCount = ref.watch(unreadNotificationCountProvider);
                    return IconButton(
                      icon: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          const Icon(Icons.notifications_outlined, size: 22),
                          if (unreadCount > 0)
                            Positioned(
                              top: -2,
                              right: -2,
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: plaza.accent,
                                  shape: BoxShape.circle,
                                ),
                                constraints: const BoxConstraints(
                                  minWidth: 15,
                                  minHeight: 15,
                                ),
                                child: Text(
                                  unreadCount > 9 ? '9+' : '$unreadCount',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 8,
                                    fontWeight: FontWeight.w900,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                        ],
                      ),
                      tooltip: 'Notifications',
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        context.push('/notifications');
                      },
                    );
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.map_outlined, size: 22),
                  tooltip: 'Campus Map',
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    context.push('/map');
                  },
                ),
                GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    context.push('/profile');
                  },
                  child: Container(
                    margin: const EdgeInsets.only(right: AppSpacing.lg),
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: plaza.accent.withValues(alpha: 0.4),
                        width: 1.5,
                      ),
                    ),
                    child: CircleAvatar(
                      radius: 17,
                      backgroundColor: isDark
                          ? Colors.grey.shade800
                          : const Color(0xFFF3E9DF),
                      backgroundImage: (profile?.avatarUrl != null &&
                              profile!.avatarUrl!.isNotEmpty)
                          ? CachedNetworkImageProvider(
                              CloudinaryUrl.thumbnail(profile.avatarUrl!),
                            )
                          : null,
                      child: (profile?.avatarUrl == null ||
                              profile!.avatarUrl!.isEmpty)
                          ? Text(
                              (profile?.fullName != null &&
                                      profile!.fullName!.isNotEmpty)
                                  ? profile.fullName![0].toUpperCase()
                                  : 'P',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: plaza.accent,
                              ),
                            )
                          : null,
                    ),
                  ),
                ),
              ],
            ),

            // ── 2. Breathable Search Bar ──
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: 6,
                ),
                child: InkWell(
                  onTap: () => context.push('/search'),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.md,
                    ),
                    decoration: BoxDecoration(
                      color: plaza.surfaceColor,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: plaza.borderColor),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.2 : 0.03,
                          ),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.search_rounded,
                          color: plaza.accent,
                          size: 20,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            'Search for hostels, items, services...',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: plaza.textSecondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Icon(
                          Icons.tune_rounded,
                          size: 18,
                          color: plaza.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // ── 2.5 Verification Prompt Banner (Unverified / Pending) ──
            SliverToBoxAdapter(
              child: _buildVerificationPromptBanner(
                context,
                profile,
                plaza,
                isDark,
              ),
            ),

            // ── 3. Live Broadcast Announcement ──
            const SliverToBoxAdapter(child: CampusAnnouncementBanner()),

            // ── 4. 1-Row Compact Campus Hub (8 Modules) ──
            SliverToBoxAdapter(child: _buildCampusHubBar(context, isDark)),

            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.sm)),

            // ── 5. Featured Lodges & Hostels ──
            _buildSectionHeader(
              'Trending Hostels',
              () => context.push('/housing'),
            ),
            SliverToBoxAdapter(
              child: housingAsync.when(
                loading: () => SizedBox(
                  height: 255,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                    ),
                    scrollDirection: Axis.horizontal,
                    itemCount: 3,
                    separatorBuilder: (context, index) =>
                        const SizedBox(width: AppSpacing.md),
                    itemBuilder: (context, index) => const SizedBox(
                      width: 290,
                      child: PlazaSkeletonCard(imageHeight: 145),
                    ),
                  ),
                ),
                error: (e, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Unable to load hostels right now.',
                          style: TextStyle(
                            color: Theme.of(context).brightness == Brightness.dark
                                ? Colors.white70
                                : Colors.black54,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: () => ref.read(featuredHousingProvider.notifier).refresh(),
                          icon: const Icon(Icons.refresh, size: 16),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ),
                data: (listings) {
                  if (listings.isEmpty) return const SizedBox.shrink();
                  return SizedBox(
                    height: 255,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                      ),
                      scrollDirection: Axis.horizontal,
                      itemCount: listings.length > 5 ? 5 : listings.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(width: AppSpacing.md),
                      itemBuilder: (context, index) =>
                          _FeaturedHousingCard(listing: listings[index]),
                    ),
                  );
                },
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 14)),

            // ── 6. Trending Marketplace Deals ──
            _buildSectionHeader(
              'Trending Marketplace Items',
              () => context.push('/marketplace'),
            ),
            _buildMarketplaceSliverGrid(marketAsync, isDark, plaza),

            // ── 7. Pull up to Explore Hub ──
            _buildExplorePullUpFooter(isDark, plaza),
          ],
        ),
      ),
    ),
  );
}

  Widget _buildVerificationPromptBanner(
    BuildContext context,
    UserProfile? profile,
    PlazaThemeExtension plaza,
    bool isDark,
  ) {
    if (profile == null || profile.isVerified) {
      return const SizedBox.shrink();
    }

    final isPending = profile.verificationStatus == 'pending';
    const accentGold = Color(0xFFD4A574);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 4,
      ),
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          context.push('/verification');
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isPending
                  ? (isDark
                      ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                      : [const Color(0xFFF1F5F9), const Color(0xFFE2E8F0)])
                  : (isDark
                      ? [const Color(0xFF241B10), const Color(0xFF1A130B)]
                      : [const Color(0xFFFDF8F3), const Color(0xFFF7ECE0)]),
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isPending
                  ? Colors.blue.withValues(alpha: 0.3)
                  : accentGold.withValues(alpha: 0.35),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isPending
                      ? Colors.blue.withValues(alpha: 0.15)
                      : accentGold.withValues(alpha: 0.15),
                ),
                child: Icon(
                  isPending
                      ? Icons.hourglass_top_rounded
                      : Icons.verified_user_outlined,
                  color: isPending ? Colors.blue : accentGold,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          isPending
                              ? 'Verification in Review'
                              : 'Verify Student Identity',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : const Color(0xFF1C1917),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: isPending
                                ? Colors.blue.withValues(alpha: 0.15)
                                : accentGold.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isPending ? 'Pending' : '+50 Pts',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: isPending ? Colors.blue : accentGold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isPending
                          ? 'Moderators are reviewing your ID. Full access unlocking soon.'
                          : 'Unlock seller privileges & roommate matching on campus.',
                      style: TextStyle(
                        fontSize: 11,
                        color: plaza.textSecondary,
                        height: 1.25,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 13,
                color: isPending ? Colors.blue : accentGold,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCampusHubBar(BuildContext context, bool isDark) {
    final modules = [
      {
        'label': 'Housing',
        'icon': Icons.home_outlined,
        'route': '/housing',
      },
      {
        'label': 'Market',
        'icon': Icons.storefront_outlined,
        'route': '/marketplace',
      },
      {
        'label': 'Roommates',
        'icon': Icons.people_outline_rounded,
        'route': '/roommates',
      },
      {
        'label': 'Study',
        'icon': Icons.menu_book_outlined,
        'route': '/academics',
      },
      {
        'label': 'Events',
        'icon': Icons.event_outlined,
        'route': '/events',
      },
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 6,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(modules.length, (index) {
          final m = modules[index];
          final icon = m['icon'] as IconData;
          final label = m['label'] as String;
          final route = m['route'] as String;
          final isComingSoon = m['comingSoon'] as bool? ?? false;

          return _AnimatedHubTile(
            index: index,
            label: label,
            icon: icon,
            color: context.plaza.accent,
            isDark: isDark,
            isComingSoon: isComingSoon,
            onTap: () {
              HapticFeedback.lightImpact();
              if (isComingSoon) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('$label is coming soon!'),
                    duration: const Duration(seconds: 2),
                  ),
                );
              } else {
                context.push(route);
              }
            },
          );
        }),
      ),
    );
  }

  Widget _buildSectionHeader(String title, VoidCallback onSeeAll) {
    return SliverToBoxAdapter(
      child: PlazaSectionHeader(
        title: title,
        actionLabel: 'See all',
        onAction: onSeeAll,
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 8, AppSpacing.lg, 8),
      ),
    );
  }

  Widget _buildMarketplaceSliverGrid(
    AsyncValue<List<MarketplaceListing>> marketAsync,
    bool isDark,
    PlazaThemeExtension plaza,
  ) {
    return marketAsync.when(
      loading: () => SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        sliver: SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: MediaQuery.of(context).size.width > 900
                ? 4
                : (MediaQuery.of(context).size.width > 600 ? 3 : 2),
            crossAxisSpacing: AppSpacing.md,
            mainAxisSpacing: AppSpacing.md,
            childAspectRatio: 0.74,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, index) => const PlazaSkeletonCard(imageHeight: 140),
            childCount: 4,
          ),
        ),
      ),
      error: (e, _) => SliverToBoxAdapter(
        child: PlazaErrorView(
          message: 'Unable to load marketplace items right now.',
          onRetry: () =>
              ref.read(trendingMarketplaceProvider.notifier).refresh(),
        ),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const SliverToBoxAdapter(
            child: SizedBox(
              height: 160,
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'No marketplace items yet.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              ),
            ),
          );
        }

        final displayItems = items.take(8).toList();

        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: MediaQuery.of(context).size.width > 900
                  ? 4
                  : (MediaQuery.of(context).size.width > 600 ? 3 : 2),
              crossAxisSpacing: AppSpacing.md,
              mainAxisSpacing: AppSpacing.md,
              childAspectRatio: 0.74,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                return _MarketplaceMiniCard(listing: displayItems[index]);
              },
              childCount: displayItems.length,
            ),
          ),
        );
      },
    );
  }

  Widget _buildExplorePullUpFooter(bool isDark, PlazaThemeExtension plaza) {
    final isTriggered = _pullUpProgress >= 0.6 || _isNavigatingToExplore;

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 24, AppSpacing.lg, 120),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: isTriggered
                ? plaza.accent.withValues(alpha: isDark ? 0.22 : 0.12)
                : (isDark ? const Color(0xFF16181D) : Colors.white),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isTriggered
                  ? plaza.accent
                  : (isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.06)),
              width: isTriggered ? 1.5 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _triggerExploreTransition,
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 18),
                child: Row(
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 44,
                          height: 44,
                          child: CircularProgressIndicator(
                            value: isTriggered ? 1.0 : _pullUpProgress,
                            strokeWidth: 2.5,
                            backgroundColor:
                                isDark ? Colors.white12 : Colors.black12,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              isTriggered
                                  ? plaza.accent
                                  : plaza.accent.withValues(alpha: 0.7),
                            ),
                          ),
                        ),
                        AnimatedRotation(
                          turns: _pullUpProgress * 0.5,
                          duration: const Duration(milliseconds: 150),
                          child: Icon(
                            Icons.explore_rounded,
                            size: 22,
                            color: isTriggered
                                ? plaza.accent
                                : (isDark ? Colors.white70 : Colors.black87),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Text(
                                isTriggered
                                    ? 'Switching to Explore...'
                                    : (_pullUpProgress > 0.2
                                        ? 'Release to Open Explore'
                                        : 'Pull up for Explore Hub'),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: isTriggered
                                      ? plaza.accent
                                      : (isDark ? Colors.white : Colors.black87),
                                ),
                              ),
                              if (isTriggered) ...[
                                const SizedBox(width: 6),
                                SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: plaza.accent,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Browse past questions, roommates, events & services',
                            style: TextStyle(
                              fontSize: 12,
                              color: plaza.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: isTriggered
                            ? plaza.accent
                            : (isDark
                                ? Colors.white10
                                : Colors.black.withValues(alpha: 0.05)),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                        color: isTriggered
                            ? Colors.white
                            : (isDark ? Colors.white70 : Colors.black87),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AnimatedHubTile extends StatefulWidget {
  final int index;
  final String label;
  final IconData icon;
  final Color color;
  final bool isDark;
  final bool isComingSoon;
  final VoidCallback onTap;

  const _AnimatedHubTile({
    required this.index,
    required this.label,
    required this.icon,
    required this.color,
    required this.isDark,
    this.isComingSoon = false,
    required this.onTap,
  });

  @override
  State<_AnimatedHubTile> createState() => _AnimatedHubTileState();
}

class _AnimatedHubTileState extends State<_AnimatedHubTile>
    with SingleTickerProviderStateMixin {
  late AnimationController _springController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _springController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 90),
      reverseDuration: const Duration(milliseconds: 160),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.88).animate(
      CurvedAnimation(parent: _springController, curve: Curves.easeInOutBack),
    );
  }

  @override
  void dispose() {
    _springController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Staggered cascade entrance on load
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 300 + (widget.index * 45)),
      curve: Curves.easeOutBack,
      builder: (context, animValue, child) {
        return Opacity(
          opacity: animValue.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1.0 - animValue) * 16),
            child: child,
          ),
        );
      },
      child: GestureDetector(
        onTapDown: (_) => _springController.forward(),
        onTapUp: (_) {
          _springController.reverse();
          widget.onTap();
        },
        onTapCancel: () => _springController.reverse(),
        child: ScaleTransition(
          scale: _scaleAnimation,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: widget.isDark
                      ? const Color(0xFF2B231B)
                      : const Color(0xFFF6EFE6),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: widget.isDark
                        ? const Color(0xFF3D3228)
                        : const Color(0xFFECE2D5),
                    width: 1,
                  ),
                ),
                child: Icon(
                  widget.icon,
                  size: 24,
                  color: widget.isDark
                      ? const Color(0xFFD4A574)
                      : const Color(0xFF2C2219),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: widget.isDark
                      ? Colors.white70
                      : const Color(0xFF2C2219),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeaturedHousingCard extends ConsumerWidget {
  final HousingListing listing;
  const _FeaturedHousingCard({required this.listing});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currencyFormatter = NumberFormat.currency(
      symbol: '₦',
      decimalDigits: 0,
    );

    return InkWell(
      onTap: () => context.push('/listing/${listing.id}', extra: listing),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 290,
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDark
                ? Colors.white10
                : Colors.black.withValues(alpha: 0.06),
          ),
          boxShadow: isDark
              ? []
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                if (listing.photos.isNotEmpty)
                  CachedNetworkImage(
                    imageUrl: CloudinaryUrl.thumbnail(listing.photos.first),
                    memCacheWidth: 500,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    height: 145,
                    placeholder: (context, url) => Pulse(
                      infinite: true,
                      child: Container(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.grey.shade900
                            : Colors.grey.shade200,
                      ),
                    ),
                    errorWidget: (context, url, error) => Container(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.grey.shade900
                          : Colors.grey.shade300,
                      child: const Center(
                        child: Icon(
                          Icons.broken_image_rounded,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                  )
                else
                  Container(
                    height: 145,
                    width: double.infinity,
                    color: plaza.accent.withValues(alpha: 0.1),
                    child: Icon(
                      Icons.apartment_rounded,
                      color: plaza.accent,
                      size: 36,
                    ),
                  ),

                // Top-left: Green Verified Pill Badge
                if (listing.isVerified)
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF107C41),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 13,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Verified',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Top-right: Heart Favorite
                Positioned(
                  top: 8,
                  right: 8,
                  child: Consumer(
                    builder: (context, ref, _) {
                      final isSaved = ref.watch(isFavoriteProvider(listing.id));
                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          ref
                              .read(toggleFavoriteControllerProvider.notifier)
                              .toggleSimple(listing.id, 'housing');
                        },
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.4),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isSaved ? Icons.favorite : Icons.favorite_border,
                            color: isSaved ? AppColors.error : Colors.white,
                            size: 15,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),

            // Details Footer with direct Chat CTA
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RichText(
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: currencyFormatter.format(listing.rentAmount),
                                style: TextStyle(
                                  color: isDark
                                      ? Colors.white
                                      : const Color(0xFF1A1A1A),
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                ),
                              ),
                              TextSpan(
                                text: ' / ${listing.rentPeriod.toLowerCase().contains("year") ? "year" : listing.rentPeriod}',
                                style: TextStyle(
                                  color: plaza.textSecondary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          listing.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Icon(
                              Icons.location_on_rounded,
                              size: 12,
                              color: plaza.accent,
                            ),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                listing.address ?? 'Campus Gate, Lafia',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: plaza.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Direct Amber Chat CTA Button
                  InkWell(
                    onTap: () async {
                      HapticFeedback.mediumImpact();
                      final photoUrl = listing.photos.isNotEmpty
                          ? listing.photos.first
                          : '';
                      final convId = await ref
                          .read(startChatControllerProvider.notifier)
                          .startChat(
                            listingId: listing.id,
                            listingType: 'housing',
                            ownerId: listing.ownerId,
                            initialMessage:
                                '[INQUIRY:housing|${listing.id}|${listing.title}|₦${listing.rentAmount}/${listing.rentPeriod}|$photoUrl]',
                          );
                      if (convId != null && context.mounted) {
                        context.push(
                          '/chat/$convId',
                          extra: 'Housing Inquiry: ${listing.title}',
                        );
                      }
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: plaza.accent,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: [
                          BoxShadow(
                            color: plaza.accent.withValues(alpha: 0.3),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.chat_bubble_rounded,
                            color: Colors.white,
                            size: 14,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Chat',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MarketplaceMiniCard extends ConsumerWidget {
  final MarketplaceListing listing;
  const _MarketplaceMiniCard({required this.listing});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currencyFormatter = NumberFormat.currency(
      symbol: '₦',
      decimalDigits: 0,
    );

    return InkWell(
      onTap: () => context.push('/marketplace/${listing.id}', extra: listing),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF16181D) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.06),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                children: [
                  if (listing.photos.isNotEmpty)
                    CachedNetworkImage(
                      imageUrl: CloudinaryUrl.thumbnail(listing.photos.first),
                      memCacheWidth: 400,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => Container(
                        color: Colors.grey.shade200,
                        child: const Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                      errorWidget: (context, url, error) => Container(
                        color: Colors.grey.shade300,
                        child: const Center(
                          child: Icon(
                            Icons.broken_image_rounded,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    )
                  else
                    Container(
                      color: plaza.accent.withValues(alpha: 0.08),
                      child: Center(
                        child: Icon(
                          Icons.shopping_bag_outlined,
                          color: plaza.accent,
                        ),
                      ),
                    ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Consumer(
                      builder: (context, ref, _) {
                        final isSaved = ref.watch(
                          isFavoriteProvider(listing.id),
                        );
                        return GestureDetector(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            ref
                                .read(toggleFavoriteControllerProvider.notifier)
                                .toggleSimple(listing.id, 'marketplace');
                          },
                          child: Container(
                            padding: const EdgeInsets.all(AppSpacing.xs),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.5),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              isSaved ? Icons.favorite : Icons.favorite_border,
                              color: isSaved ? AppColors.error : Colors.white,
                              size: 14,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          listing.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          currencyFormatter.format(listing.price),
                          style: TextStyle(
                            color: plaza.accent,
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () async {
                      HapticFeedback.lightImpact();
                      final photoUrl = listing.photos.isNotEmpty
                          ? listing.photos.first
                          : '';
                      final convId = await ref
                          .read(startChatControllerProvider.notifier)
                          .startChat(
                            listingId: listing.id,
                            listingType: 'marketplace',
                            ownerId: listing.sellerId,
                            initialMessage:
                                '[INQUIRY:marketplace|${listing.id}|${listing.title}|₦${listing.price}|$photoUrl]',
                          );
                      if (convId != null && context.mounted) {
                        context.push(
                          '/chat/$convId',
                          extra: 'Market Inquiry: ${listing.title}',
                        );
                      }
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isDark
                              ? Colors.white24
                              : Colors.black.withValues(alpha: 0.15),
                          width: 1,
                        ),
                      ),
                      child: Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 13,
                        color: plaza.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
