import 'package:flutter/material.dart';
import '../../../core/utils/cloudinary_url_helper.dart';
import '../../../shared/widgets/plaza_image.dart';
import '../../../shared/widgets/plaza_avatar.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'dart:ui';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/utils/location_service.dart';
import 'package:plaza/core/config/campus_config.dart';
import '../../../core/providers/campus_provider.dart';
import 'package:plaza/features/chat/providers/chat_provider.dart';
import 'package:plaza/features/chat/repositories/chat_repository.dart';
import 'package:plaza/features/favorites/providers/favorites_provider.dart';
import 'package:plaza/shared/widgets/report_bottom_sheet.dart';
import 'package:plaza/shared/widgets/video_tour_player.dart';
import 'package:plaza/shared/widgets/plaza_button.dart';
import 'package:plaza/shared/widgets/guest_prompt_sheet.dart';
import 'package:go_router/go_router.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'package:plaza/features/favorites/widgets/save_to_collection_sheet.dart';
import 'package:plaza/features/chat/providers/deal_provider.dart';
import 'package:plaza/shared/widgets/universal_share_sheet.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../shared/utils/plaza_share_formatter.dart';
import '../models/housing_listing.dart';
import 'edit_housing_screen.dart';
import 'package:plaza/core/services/funnel_tracker.dart';
import 'package:plaza/features/monetization/widgets/boost_listing_bottom_sheet.dart';

class ListingDetailScreen extends ConsumerStatefulWidget {
  final HousingListing listing;

  const ListingDetailScreen({super.key, required this.listing});

  @override
  ConsumerState<ListingDetailScreen> createState() => _ListingDetailScreenState();
}

class _ListingDetailScreenState extends ConsumerState<ListingDetailScreen> {
  final PageController _pageController = PageController();
  int _currentPhotoIndex = 0;
  bool _headerShowingVideo = false;
  bool _bodyInlineVideoActive = false;

  @override
  void initState() {
    super.initState();
    FunnelTracker.track(
      'item_view',
      listingId: widget.listing.id,
      listingType: 'housing',
      metadata: {'price': widget.listing.rentAmount, 'category': widget.listing.category},
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _openInspectionSheet(BuildContext context) {
    final currentUserId = ref.read(authUserProvider).value?.id;
    if (currentUserId == null) {
      GuestPromptSheet.show(
        context,
        actionTitle: 'Sign in to Book Inspection',
        message: 'Sign in in 1 tap to schedule a free lodge inspection with the verified caretaker.',
      );
      return;
    }
    HapticFeedback.mediumImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _ScheduleInspectionSheet(listing: widget.listing),
    );
  }

  void _openContactOptions(BuildContext context) {
    final currentUserId = ref.read(authUserProvider).value?.id;
    if (currentUserId == null) {
      GuestPromptSheet.show(
        context,
        actionTitle: 'Sign in to Contact Host',
        message: 'Create an account to schedule inspections and contact verified property managers.',
      );
      return;
    }
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1F2937) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Text(
                  'Contact Property Host',
                  style: GoogleFonts.dmSerifDisplay(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.event_available_rounded, color: Colors.blue),
                  ),
                  title: const Text('Schedule Physical Inspection', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Book a date to visit the property in person', style: TextStyle(fontSize: 12)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _openInspectionSheet(context);
                  },
                ),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.shield_outlined, color: Colors.green),
                  ),
                  title: const Text('Verified In-App Inquiry', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Chat securely with official fraud protection', style: TextStyle(fontSize: 12)),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final photoUrl = widget.listing.photos.isNotEmpty ? widget.listing.photos.first : '';
                    final convId = await ref.read(startChatControllerProvider.notifier).startChat(
                          listingId: widget.listing.id,
                          listingType: 'housing',
                          ownerId: widget.listing.ownerId,
                          initialMessage: '[INQUIRY:housing|${widget.listing.id}|${widget.listing.title}|₦${widget.listing.rentAmount}/${widget.listing.rentPeriod}|$photoUrl]',
                        );
                    if (convId != null && context.mounted) {
                      context.push('/chat/$convId', extra: 'Housing Inquiry: ${widget.listing.title}');
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _shareListing(BuildContext context) {
    HapticFeedback.lightImpact();
    final deepLink = '${AppConstants.webAppUrl}/housing/${widget.listing.id}';
    final formattedMessage = PlazaShareFormatter.formatHousing(
      title: widget.listing.title,
      rentAmount: widget.listing.rentAmount,
      rentPeriod: widget.listing.rentPeriod,
      address: widget.listing.address,
      noSuddenIncrement: widget.listing.noSuddenIncrement,
      hasVideo: widget.listing.videoUrl != null,
      deepLink: deepLink,
    );

    UniversalShareSheet.show(
      context,
      title: widget.listing.title,
      subtitle: '${PlazaCurrency.format(widget.listing.rentAmount)}/${widget.listing.rentPeriod} • ${widget.listing.address ?? "FULAFIA Campus"}',
      categoryLabel: 'Campus Housing',
      categoryColor: Colors.blue,
      imageUrl: widget.listing.photos.isNotEmpty ? widget.listing.photos.first : null,
      deepLink: deepLink,
      shareText: formattedMessage,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: plaza.bg,
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // ── Image Gallery App Bar ──
              SliverAppBar(
                expandedHeight: 340,
                pinned: true,
                stretch: true,
                backgroundColor: plaza.bg,
                elevation: 0,
                leading: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: _buildGlassButton(Icons.arrow_back_ios_new_rounded, () => context.pop(), isDark),
                ),
                actions: [
                  // Share Button
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: _buildGlassButton(
                      Icons.share_outlined,
                      () => _shareListing(context),
                      isDark,
                    ),
                  ),
                  // Favorite Button
                  Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Consumer(
                      builder: (context, ref, child) {
                        final isFav = ref.watch(isFavoriteProvider(widget.listing.id));
                        return _buildGlassButton(
                          isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                          () {
                            final user = ref.read(authUserProvider).value;
                            if (user == null) {
                              GuestPromptSheet.show(
                                context,
                                actionTitle: 'Sign in to Save Lodges',
                                message: 'Save your favorite hostels and lodges into custom collections.',
                              );
                              return;
                            }
                            HapticFeedback.lightImpact();
                            if (isFav) {
                              ref.read(toggleFavoriteControllerProvider.notifier).toggle(widget.listing.id, 'housing', true);
                            } else {
                              SaveToCollectionSheet.show(context, widget.listing.id, 'housing');
                            }
                          },
                          isDark,
                          iconColor: isFav ? Colors.redAccent : null,
                        );
                      },
                    ),
                  ),
                  // More / Report Button
                  Padding(
                    padding: const EdgeInsets.only(right: 8.0, top: 8.0, bottom: 8.0),
                    child: _buildGlassButton(
                      Icons.more_horiz_rounded,
                      () => ReportBottomSheet.show(
                        context,
                        targetId: widget.listing.id,
                        targetType: 'housing',
                        reportedUserId: widget.listing.ownerId,
                      ),
                      isDark,
                    ),
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  stretchModes: const [StretchMode.zoomBackground],
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (_headerShowingVideo && widget.listing.videoUrl != null)
                        Container(
                          color: Colors.black,
                          child: VideoTourPlayer(
                            videoUrl: widget.listing.videoUrl!,
                            posterUrl: widget.listing.photos.isNotEmpty ? widget.listing.photos.first : null,
                            autoPlay: true,
                          ),
                        )
                      else if (widget.listing.photos.isNotEmpty) ...[
                        PageView.builder(
                          controller: _pageController,
                          onPageChanged: (idx) => setState(() => _currentPhotoIndex = idx),
                          itemCount: widget.listing.photos.length,
                          itemBuilder: (context, index) {
                            return PlazaImage(
                              imageUrl: widget.listing.photos[index],
                              width: double.infinity,
                              height: double.infinity,
                              memCacheWidth: 1000,
                              category: PlazaImageCategory.housing,
                              fallbackLabel: widget.listing.title,
                            );
                          },
                        ),
                      ] else
                        Container(
                          color: isDark ? Colors.grey.shade900 : Colors.grey.shade200,
                          child: Icon(Icons.house_rounded, size: 80, color: isDark ? Colors.grey.shade800 : Colors.grey.shade400),
                        ),

                      // Header Media Switcher Pill (Photos vs Video Tour)
                      if (widget.listing.videoUrl != null)
                        Positioned(
                          bottom: 30,
                          left: 16,
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.75),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: Colors.white24, width: 0.8),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.3),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GestureDetector(
                                  onTap: () {
                                    if (_headerShowingVideo) {
                                      HapticFeedback.selectionClick();
                                      setState(() => _headerShowingVideo = false);
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: !_headerShowingVideo ? Colors.white : Colors.transparent,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.photo_library_rounded,
                                          size: 13,
                                          color: !_headerShowingVideo ? Colors.black : Colors.white70,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Photos (${widget.listing.photos.length})',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: !_headerShowingVideo ? Colors.black : Colors.white70,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 2),
                                GestureDetector(
                                  onTap: () {
                                    if (!_headerShowingVideo) {
                                      HapticFeedback.selectionClick();
                                      setState(() => _headerShowingVideo = true);
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: _headerShowingVideo ? Colors.blueAccent : Colors.transparent,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.play_circle_fill_rounded,
                                          size: 13,
                                          color: Colors.white,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'Virtual Tour',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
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

                      // Right-side indicator (Photo Counter OR Video Fullscreen / Verified chip)
                      if (!_headerShowingVideo && widget.listing.photos.isNotEmpty)
                        Positioned(
                          bottom: 30,
                          right: 16,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(16)),
                            child: Text(
                              '${_currentPhotoIndex + 1} / ${widget.listing.photos.length}',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                          ),
                        )
                      else if (_headerShowingVideo && widget.listing.videoUrl != null)
                        Positioned(
                          bottom: 30,
                          right: 16,
                          child: GestureDetector(
                            onTap: () {
                              HapticFeedback.mediumImpact();
                              VideoTourPlayer.show(
                                context,
                                widget.listing.videoUrl!,
                                title: widget.listing.title,
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.75),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.white24, width: 0.8),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.fullscreen_rounded, color: Colors.white, size: 16),
                                  SizedBox(width: 4),
                                  Text(
                                    'Expand',
                                    style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                      // Bottom gradient overlay to blend with content
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: Container(
                          height: 60,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [plaza.bg, Colors.transparent],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ── Content Area ──
              SliverToBoxAdapter(
                child: Container(
                  decoration: BoxDecoration(
                    color: plaza.bg,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                  ),
                  transform: Matrix4.translationValues(0.0, -24.0, 0.0),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.xl, AppSpacing.xl, 130),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Title
                        Text(
                          widget.listing.title,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w900,
                            fontSize: 24,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),

                        // Dynamic Rating & Verification Badges
                        Consumer(
                          builder: (context, ref, _) {
                            final reviewsAsync = ref.watch(listingReviewsProvider(widget.listing.id));
                            return reviewsAsync.when(
                              data: (reviews) {
                                final count = reviews.length;
                                final avg = count > 0
                                    ? reviews.map((r) => r.rating).reduce((a, b) => a + b) / count
                                    : 5.0;
                                return Row(
                                  children: [
                                    Icon(Icons.star_rounded, color: Colors.amber.shade500, size: 20),
                                    const SizedBox(width: 4),
                                    Text(
                                      count > 0 ? avg.toStringAsFixed(1) : 'New',
                                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      count > 0 ? '($count ${count == 1 ? 'review' : 'reviews'})' : '(No reviews yet)',
                                      style: TextStyle(color: plaza.textSecondary, fontSize: 13),
                                    ),
                                    const SizedBox(width: 12),
                                    if (widget.listing.isVerified)
                                      Row(
                                        children: [
                                          const Icon(Icons.verified_rounded, color: Colors.blue, size: 16),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Verified Lodge',
                                            style: TextStyle(color: plaza.textSecondary, fontWeight: FontWeight.bold, fontSize: 13),
                                          ),
                                        ],
                                      ),
                                  ],
                                );
                              },
                              loading: () => const SizedBox.shrink(),
                              error: (error, stack) => const SizedBox.shrink(),
                            );
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Address / Location
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.location_on_rounded, color: plaza.accent, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                widget.listing.address ?? 'FULAFIA Campus Vicinity',
                                style: theme.textTheme.bodyLarge?.copyWith(color: plaza.textSecondary, fontSize: 14),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        const Divider(height: 1),
                        const SizedBox(height: AppSpacing.lg),

                        // Host Profile Snippet
                        Consumer(
                          builder: (context, ref, child) {
                            final ownerProfileAsync = ref.watch(userProfileByIdProvider(widget.listing.ownerId));
                            return ownerProfileAsync.when(
                              data: (profile) => InkWell(
                                onTap: () => context.push('/public-profile/${widget.listing.ownerId}'),
                                borderRadius: BorderRadius.circular(16),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 6.0),
                                  child: Row(
                                    children: [
                                      PlazaAvatar(
                                        avatarUrl: profile?.avatarUrl,
                                        name: profile?.fullName,
                                        radius: 26,
                                        isVerified: profile?.isVerified ?? false,
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Managed by ${profile?.fullName ?? 'Verified Landlord'}',
                                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                                            ),
                                            Text(
                                              'Property Agent · Member since ${profile != null ? DateFormat.y().format(profile.createdAt) : '2024'}',
                                              style: TextStyle(color: plaza.textSecondary, fontSize: 12),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                                    ],
                                  ),
                                ),
                              ),
                              loading: () => const SizedBox.shrink(),
                              error: (error, stack) => const SizedBox.shrink(),
                            );
                          },
                        ),

                        const SizedBox(height: AppSpacing.lg),
                        const Divider(height: 1),
                        const SizedBox(height: AppSpacing.lg),

                        // Quick Info Tags
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            _buildInfoTag(Icons.category_rounded, widget.listing.category, isDark),
                            if (widget.listing.noSuddenIncrement)
                              _buildInfoTag(Icons.shield_rounded, 'Stable Rent Pledge', isDark, color: Colors.green),
                            if (widget.listing.videoUrl != null)
                              _buildInfoTag(Icons.videocam_rounded, 'Video Tour Available', isDark, color: Colors.blueAccent),
                            Consumer(
                              builder: (context, ref, child) {
                                String dist = '?';
                                if (widget.listing.latitude != null && widget.listing.longitude != null) {
                                  final activeCampus = ref.watch(activeCampusProvider);
                                  final campusDist = LocationUtils.distanceToCampusInKm(
                                    lat: widget.listing.latitude!,
                                    lng: widget.listing.longitude!,
                                    campus: activeCampus,
                                  );
                                  dist = campusDist != null
                                      ? '${campusDist.toStringAsFixed(1)} km from ${activeCampus.shortName}'
                                      : '?';
                                }
                                return _buildInfoTag(Icons.map_rounded, dist, isDark);
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xl),

                        // ── Zero Inspection Fee Guarantee ──
                        Container(
                          margin: const EdgeInsets.only(bottom: AppSpacing.xl),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.green.withValues(alpha: isDark ? 0.12 : 0.08),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.green.withValues(alpha: isDark ? 0.35 : 0.25),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.verified_user_rounded, color: Colors.green, size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Zero Inspection Fee Guarantee',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w900,
                                        color: isDark ? Colors.green.shade300 : Colors.green.shade800,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onPressed: () {
                                      HapticFeedback.lightImpact();
                                      ReportBottomSheet.show(
                                        context,
                                        targetId: widget.listing.id,
                                        targetType: 'housing',
                                        reportedUserId: widget.listing.ownerId,
                                      );
                                    },
                                    child: const Text(
                                      'Report Extortion',
                                      style: TextStyle(
                                        color: Colors.redAccent,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Never pay viewing fees! FULAFIA campus standards strictly forbid charging students for room inspection. Any caretaker demanding advance viewing money will be permanently blacklisted.',
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.35,
                                  color: isDark ? Colors.white70 : const Color(0xFF2C2219),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Video Walkthrough Preview Card
                        if (widget.listing.videoUrl != null) ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Virtual Video Walkthrough',
                                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Campus verified • Genuine video walkthrough',
                                    style: TextStyle(fontSize: 12, color: Colors.grey),
                                  ),
                                ],
                              ),
                              if (!_bodyInlineVideoActive)
                                TextButton.icon(
                                  onPressed: () {
                                    HapticFeedback.lightImpact();
                                    VideoTourPlayer.show(
                                      context,
                                      widget.listing.videoUrl!,
                                      title: widget.listing.title,
                                      posterUrl: widget.listing.photos.isNotEmpty ? widget.listing.photos.first : null,
                                    );
                                  },
                                  icon: const Icon(Icons.fullscreen_rounded, size: 18),
                                  label: const Text('Maximize', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (_bodyInlineVideoActive)
                            Container(
                              height: 230,
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: Colors.black,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: Colors.blueAccent.withValues(alpha: 0.4)),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.2),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(20),
                                    child: VideoTourPlayer(
                                      videoUrl: widget.listing.videoUrl!,
                                      posterUrl: widget.listing.photos.isNotEmpty ? widget.listing.photos.first : null,
                                      autoPlay: true,
                                    ),
                                  ),
                                  Positioned(
                                    top: 10,
                                    right: 10,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Material(
                                          color: Colors.black54,
                                          shape: const CircleBorder(),
                                          child: IconButton(
                                            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                                            padding: EdgeInsets.zero,
                                            icon: const Icon(Icons.fullscreen_rounded, color: Colors.white, size: 20),
                                            tooltip: 'Full Screen',
                                            onPressed: () {
                                              HapticFeedback.lightImpact();
                                              VideoTourPlayer.show(
                                                context,
                                                widget.listing.videoUrl!,
                                                title: widget.listing.title,
                                                posterUrl: widget.listing.photos.isNotEmpty ? widget.listing.photos.first : null,
                                              );
                                            },
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Material(
                                          color: Colors.black54,
                                          shape: const CircleBorder(),
                                          child: IconButton(
                                            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                                            padding: EdgeInsets.zero,
                                            icon: const Icon(Icons.close_rounded, color: Colors.white, size: 18),
                                            tooltip: 'Close Inline Video',
                                            onPressed: () {
                                              HapticFeedback.lightImpact();
                                              setState(() => _bodyInlineVideoActive = false);
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.mediumImpact();
                                setState(() => _bodyInlineVideoActive = true);
                              },
                              child: Container(
                                height: 180,
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: Colors.blue.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
                                  image: widget.listing.photos.isNotEmpty
                                      ? DecorationImage(
                                          image: CachedNetworkImageProvider(
                                            CloudinaryUrl.card(widget.listing.photos.first),
                                          ),
                                          fit: BoxFit.cover,
                                          colorFilter: ColorFilter.mode(
                                            Colors.black.withValues(alpha: 0.5),
                                            BlendMode.darken,
                                          ),
                                        )
                                      : null,
                                ),
                                child: Stack(
                                  children: [
                                    Center(
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(14),
                                            decoration: BoxDecoration(
                                              color: Colors.blueAccent.withValues(alpha: 0.9),
                                              shape: BoxShape.circle,
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.blueAccent.withValues(alpha: 0.5),
                                                  blurRadius: 16,
                                                  spreadRadius: 2,
                                                ),
                                              ],
                                            ),
                                            child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 36),
                                          ),
                                          const SizedBox(height: 10),
                                          const Text(
                                            'Play Inline Video Tour',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w900,
                                              fontSize: 15,
                                              shadows: [
                                                Shadow(color: Colors.black87, blurRadius: 4),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Tap to stream walkthrough right here',
                                            style: TextStyle(
                                              color: Colors.white.withValues(alpha: 0.85),
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              shadows: const [
                                                Shadow(color: Colors.black87, blurRadius: 4),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Positioned(
                                      top: 12,
                                      left: 12,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withValues(alpha: 0.6),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: Colors.white24, width: 0.8),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.shield_outlined, color: Colors.amberAccent, size: 14),
                                            SizedBox(width: 4),
                                            Text(
                                              'Verified Room Specs',
                                              style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          const SizedBox(height: AppSpacing.xl),
                          const Divider(height: 1),
                          const SizedBox(height: AppSpacing.xl),
                        ],

                        // Description
                        if (widget.listing.description != null && widget.listing.description!.isNotEmpty) ...[
                          const Text('About this Accommodation', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            widget.listing.description!,
                            style: theme.textTheme.bodyMedium?.copyWith(height: 1.6, color: isDark ? Colors.white70 : Colors.black87),
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          const Divider(height: 1),
                          const SizedBox(height: AppSpacing.xl),
                        ],

                        // ── Rent & Move-in Breakdown Card ──
                        const Text(
                          'Rent & Move-in Breakdown',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFF10B981).withValues(alpha: 0.3),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF10B981).withValues(alpha: 0.06),
                                blurRadius: 16,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF10B981).withValues(alpha: 0.15),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.verified_user_rounded,
                                          size: 16,
                                          color: Color(0xFF10B981),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      const Text(
                                        '0% Agent Fee Guarantee',
                                        style: TextStyle(
                                          color: Color(0xFF10B981),
                                          fontWeight: FontWeight.w900,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF10B981).withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Text(
                                      'SAVED ₦30k+',
                                      style: TextStyle(
                                        color: Color(0xFF10B981),
                                        fontWeight: FontWeight.w900,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              const Divider(height: 1),
                              const SizedBox(height: 14),

                              _buildRentBreakdownRow(
                                label: 'Base Accommodation Rent',
                                value: PlazaCurrency.format(
                                  widget.listing.rentAmount,
                                  period: widget.listing.rentPeriod,
                                ),
                                isBold: true,
                                context: context,
                              ),
                              const SizedBox(height: 10),
                              _buildRentBreakdownRow(
                                label: 'Agent Commission / Inspection',
                                value: '₦0 (FREE)',
                                valueColor: const Color(0xFF10B981),
                                isBold: true,
                                badgeText: 'DIRECT CARETAKER',
                                context: context,
                              ),
                              const SizedBox(height: 10),
                              _buildRentBreakdownRow(
                                label: 'Tenancy Agreement Form',
                                value: 'Included',
                                context: context,
                              ),
                              const SizedBox(height: 10),
                              _buildRentBreakdownRow(
                                label: 'Caution Deposit',
                                value: 'Refundable',
                                context: context,
                              ),
                              const SizedBox(height: 14),
                              const Divider(height: 1),
                              const SizedBox(height: 14),

                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Total Rent Payable',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 15,
                                    ),
                                  ),
                                  Text(
                                    PlazaCurrency.format(
                                      widget.listing.rentAmount,
                                      period: widget.listing.rentPeriod,
                                    ),
                                    style: TextStyle(
                                      color: plaza.accent,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 18,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Plaza eliminates exploitative middleman cuts for FULAFIA students. Inspect in-person or connect directly with the verified host.',
                                style: TextStyle(
                                  color: plaza.textSecondary,
                                  fontSize: 11,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        const Divider(height: 1),
                        const SizedBox(height: AppSpacing.xl),

                        // Campus Location & Commute Card
                        Consumer(
                          builder: (context, ref, _) {
                            final activeCampus = ref.watch(activeCampusProvider);
                            final addressText = widget.listing.address ?? 'Campus Area';
                            final lat = widget.listing.latitude ??
                                CampusConfig.resolveCoordinatesForText(addressText, campus: activeCampus).latitude;
                            final lng = widget.listing.longitude ??
                                CampusConfig.resolveCoordinatesForText(addressText, campus: activeCampus).longitude;
                            final km = LocationUtils.distanceToCampusInKm(lat: lat, lng: lng, campus: activeCampus);
                            final commuteText = LocationUtils.formatCommuteGuidance(km);

                            return Container(
                              margin: const EdgeInsets.only(bottom: AppSpacing.xl),
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: plaza.accent.withValues(alpha: 0.12),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(Icons.location_on_rounded, color: plaza.accent, size: 20),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              'Campus Location & Commute',
                                              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                                            ),
                                            Text(
                                              addressText,
                                              style: TextStyle(
                                                color: plaza.textSecondary,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w500,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: Colors.blue.withValues(alpha: isDark ? 0.15 : 0.08),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: Colors.blue.withValues(alpha: 0.2)),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.directions_walk_rounded, color: Colors.blue, size: 18),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            commuteText,
                                            style: const TextStyle(
                                              color: Colors.blue,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          onPressed: () => context.go('/map'),
                                          icon: const Icon(Icons.map_outlined, size: 16),
                                          label: const Text('View on Map', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                          style: OutlinedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(vertical: 10),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: ElevatedButton.icon(
                                          onPressed: () {
                                            HapticFeedback.lightImpact();
                                            LocationUtils.openWalkingDirections(lat, lng);
                                          },
                                          icon: const Icon(Icons.turn_right_rounded, size: 16),
                                          label: const Text('Directions', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: plaza.accent,
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(vertical: 10),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                            elevation: 0,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const Divider(height: 1),
                        const SizedBox(height: AppSpacing.xl),

                        // Amenities
                        if (widget.listing.amenities.isNotEmpty) ...[
                          const Text('Facilities & Amenities', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                          const SizedBox(height: AppSpacing.md),
                          ...widget.listing.amenities.map((a) => Padding(
                                padding: const EdgeInsets.only(bottom: 12.0),
                                child: Row(
                                  children: [
                                    Icon(Icons.check_circle_outline_rounded, color: Colors.green, size: 22),
                                    const SizedBox(width: 12),
                                    Text(a, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                                  ],
                                ),
                              )),
                          const SizedBox(height: AppSpacing.xl),
                          const Divider(height: 1),
                          const SizedBox(height: AppSpacing.xl),
                        ],

                        // House Rules
                        if (widget.listing.houseRules != null && widget.listing.houseRules!.isNotEmpty) ...[
                          const Text('Lodge Rules & Terms', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                          const SizedBox(height: AppSpacing.md),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              widget.listing.houseRules!,
                              style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          const Divider(height: 1),
                          const SizedBox(height: AppSpacing.xl),
                        ],

                        // Student Reviews Section
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Verified Tenant Reviews', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                            Consumer(builder: (context, ref, _) {
                              final reviews = ref.watch(listingReviewsProvider(widget.listing.id)).value ?? [];
                              return Text('${reviews.length} total', style: TextStyle(color: plaza.textSecondary, fontWeight: FontWeight.bold, fontSize: 13));
                            }),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Consumer(
                          builder: (context, ref, _) {
                            final reviewsAsync = ref.watch(listingReviewsProvider(widget.listing.id));
                            return reviewsAsync.when(
                              data: (reviews) {
                                if (reviews.isEmpty) {
                                  return Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(20),
                                    decoration: BoxDecoration(
                                      color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.03),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Center(
                                      child: Column(
                                        children: [
                                          Icon(Icons.rate_review_outlined, color: plaza.textSecondary, size: 36),
                                          const SizedBox(height: 8),
                                          Text(
                                            'No tenant reviews yet for this lodge.',
                                            style: TextStyle(color: plaza.textSecondary, fontWeight: FontWeight.w600, fontSize: 13),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }
                                return Column(
                                  children: reviews.map((rev) {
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
                                            Text(rev.comment!, style: theme.textTheme.bodyMedium?.copyWith(height: 1.4)),
                                          ],
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                );
                              },
                              loading: () => const Center(child: CircularProgressIndicator()),
                              error: (error, stack) => Text('Error loading reviews: $error'),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          // ── Bottom Fixed Action Bar ──
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ClipRRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                child: Container(
                  padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, MediaQuery.of(context).padding.bottom + AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.black : Colors.white).withValues(alpha: 0.88),
                    border: Border(top: BorderSide(color: Colors.grey.withValues(alpha: 0.2))),
                  ),
                  child: Row(
                    children: [
                      // Price Column
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    PlazaCurrency.format(widget.listing.rentAmount),
                                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20),
                                  ),
                                  Text(
                                    ' / ${widget.listing.rentPeriod.toLowerCase().contains("session") ? "session" : widget.listing.rentPeriod.toLowerCase().contains("sem") ? "sem" : widget.listing.rentPeriod.toLowerCase().contains("mo") ? "mo" : "yr"}',
                                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: plaza.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            const Text('No agency fee required', style: TextStyle(fontSize: 10, color: Colors.green, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Contact Host or Manage Button
                      Consumer(
                        builder: (context, ref, child) {
                          final currentUserId = ref.read(authUserProvider).value?.id;
                          final isOwner = currentUserId == widget.listing.ownerId;
                          final chatState = ref.watch(startChatControllerProvider);

                          if (isOwner) {
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                PlazaButton(
                                  label: 'Boost',
                                  icon: Icons.bolt_rounded,
                                  variant: PlazaButtonVariant.secondary,
                                  expanded: false,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  onPressed: () {
                                    HapticFeedback.mediumImpact();
                                    BoostListingBottomSheet.show(
                                      context,
                                      listingId: widget.listing.id,
                                      listingTitle: widget.listing.title,
                                      listingType: 'housing',
                                      photoUrl: widget.listing.photos.isNotEmpty ? widget.listing.photos.first : null,
                                      currentPrice: widget.listing.rentAmount,
                                    );
                                  },
                                ),
                                const SizedBox(width: 8),
                                PlazaButton(
                                  label: 'Edit Post',
                                  icon: Icons.edit_rounded,
                                  expanded: false,
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  onPressed: () {
                                    HapticFeedback.mediumImpact();
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => EditHousingScreen(listing: widget.listing),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            );
                          }

                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              PlazaButton(
                                label: 'Contact host',
                                icon: Icons.phone_in_talk_rounded,
                                variant: PlazaButtonVariant.secondary,
                                expanded: false,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                onPressed: () => _openContactOptions(context),
                              ),
                              const SizedBox(width: 8),
                              PlazaButton(
                                label: 'Chat host',
                                icon: Icons.chat_bubble_rounded,
                                expanded: false,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                loading: chatState.isLoading,
                                onPressed: chatState.isLoading
                                    ? null
                                    : () async {
                                        final currentUserId = ref.read(authUserProvider).value?.id;
                                        if (currentUserId == null) {
                                          GuestPromptSheet.show(
                                            context,
                                            actionTitle: 'Sign in to Message Host',
                                            message: 'Create a free Plaza account to chat directly with verified student lodge hosts and caretakers.',
                                          );
                                          return;
                                        }
                                        HapticFeedback.mediumImpact();
                                        final photoUrl = widget.listing.photos.isNotEmpty ? widget.listing.photos.first : '';
                                        final convId = await ref.read(startChatControllerProvider.notifier).startChat(
                                              listingId: widget.listing.id,
                                              listingType: 'housing',
                                              ownerId: widget.listing.ownerId,
                                              initialMessage: '[INQUIRY:housing|${widget.listing.id}|${widget.listing.title}|₦${widget.listing.rentAmount}/${widget.listing.rentPeriod}|$photoUrl]',
                                            );
                                        if (convId != null && context.mounted) {
                                          context.push('/chat/$convId', extra: 'Housing Inquiry: ${widget.listing.title}');
                                        }
                                      },
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlassButton(IconData icon, VoidCallback onTap, bool isDark, {Color? iconColor}) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isDark ? Colors.black.withValues(alpha: 0.4) : Colors.white.withValues(alpha: 0.7),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
            ),
            child: Icon(icon, size: 18, color: iconColor ?? (isDark ? Colors.white : Colors.black87)),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoTag(IconData icon, String text, bool isDark, {Color? color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: (color ?? Colors.grey).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: (color ?? Colors.grey).withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color ?? (isDark ? Colors.white70 : Colors.black87)),
          const SizedBox(width: 8),
          Text(
            text,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12,
              color: color ?? (isDark ? Colors.white70 : Colors.black87),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRentBreakdownRow({
    required String label,
    required String value,
    required BuildContext context,
    bool isBold = false,
    Color? valueColor,
    String? badgeText,
  }) {
    final plaza = context.plaza;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: isBold ? null : plaza.textSecondary,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        if (badgeText != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            margin: const EdgeInsets.only(right: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              badgeText,
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                color: Color(0xFF10B981),
              ),
            ),
          ),
        ],
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
            color: valueColor ?? (isBold ? null : plaza.textSecondary),
          ),
        ),
      ],
    );
  }
}

// ── Schedule Inspection Sheet ──
class _ScheduleInspectionSheet extends ConsumerStatefulWidget {
  final HousingListing listing;
  const _ScheduleInspectionSheet({required this.listing});

  @override
  ConsumerState<_ScheduleInspectionSheet> createState() => _ScheduleInspectionSheetState();
}

class _ScheduleInspectionSheetState extends ConsumerState<_ScheduleInspectionSheet> {
  String _selectedDay = 'Tomorrow'; // 'Today', 'Tomorrow', 'This Weekend'
  String _selectedTimeSlot = 'Morning (10:00 AM)';
  bool _isSending = false;

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey.shade900 : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 18),
            const Text('Schedule a Lodge Inspection', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
            const SizedBox(height: 4),
            Text(
              'Select your preferred day and time to physically inspect ${widget.listing.title}.',
              style: TextStyle(color: plaza.textSecondary, fontSize: 12),
            ),
            const SizedBox(height: 18),

            // Preferred Day
            const Text('1. Preferred Day', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                _buildChoiceChip('Today', _selectedDay == 'Today', (s) => setState(() => _selectedDay = 'Today')),
                _buildChoiceChip('Tomorrow', _selectedDay == 'Tomorrow', (s) => setState(() => _selectedDay = 'Tomorrow')),
                _buildChoiceChip('This Saturday', _selectedDay == 'This Saturday', (s) => setState(() => _selectedDay = 'This Saturday')),
              ],
            ),
            const SizedBox(height: 16),

            // Preferred Time Slot
            const Text('2. Preferred Time Slot', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                _buildChoiceChip('Morning (10:00 AM)', _selectedTimeSlot == 'Morning (10:00 AM)', (s) => setState(() => _selectedTimeSlot = 'Morning (10:00 AM)')),
                _buildChoiceChip('Afternoon (2:00 PM)', _selectedTimeSlot == 'Afternoon (2:00 PM)', (s) => setState(() => _selectedTimeSlot = 'Afternoon (2:00 PM)')),
                _buildChoiceChip('Evening (5:00 PM)', _selectedTimeSlot == 'Evening (5:00 PM)', (s) => setState(() => _selectedTimeSlot = 'Evening (5:00 PM)')),
              ],
            ),
            const SizedBox(height: 16),

            // 100% Free Inspection Guarantee Notice
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: isDark ? 0.15 : 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.withValues(alpha: 0.25)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.shield_rounded, color: Colors.green, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '100% Free Inspection: Never wire inspection or viewing money to anyone before physically checking this room.',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, height: 1.3),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Book Button
            SizedBox(
              width: double.infinity,
              child: PlazaButton(
                label: 'Send Inspection Request',
                icon: Icons.send_rounded,
                loading: _isSending,
                padding: const EdgeInsets.symmetric(vertical: 14),
                onPressed: _isSending
                    ? null
                    : () async {
                        setState(() => _isSending = true);
                        HapticFeedback.mediumImpact();

                        final convId = await ref.read(startChatControllerProvider.notifier).startChat(
                              listingId: widget.listing.id,
                              listingType: 'housing',
                              ownerId: widget.listing.ownerId,
                            );

                        final user = ref.read(authUserProvider).value;
                        if (convId != null && user != null) {
                          // Send inspection message
                          await ref.read(chatRepositoryProvider).sendMessage(
                                convId,
                                user.id,
                                'Hi! I would like to schedule a lodge inspection for ${widget.listing.title} on $_selectedDay during the $_selectedTimeSlot slot. Is the caretaker available?',
                              );
                          FunnelTracker.track(
                            'inspection_requested',
                            listingId: widget.listing.id,
                            listingType: 'housing',
                            metadata: {'day': _selectedDay, 'slot': _selectedTimeSlot},
                          );
                          if (!context.mounted) return;
                          Navigator.pop(context);
                          context.push('/chat/$convId', extra: 'Inspection Scheduled: ${widget.listing.title}');
                        }
                        if (mounted) setState(() => _isSending = false);
                      },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChoiceChip(String label, bool isSelected, Function(bool) onSelected) {
    final plaza = context.plaza;
    return ChoiceChip(
      selected: isSelected,
      label: Text(label),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        color: isSelected ? Colors.white : plaza.textSecondary,
      ),
      selectedColor: plaza.accent,
      onSelected: onSelected,
    );
  }
}
