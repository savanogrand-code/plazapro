import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../shared/widgets/plaza_image.dart';
import '../../../shared/widgets/plaza_avatar.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import '../../../core/utils/location_service.dart';
import '../../../core/config/campus_config.dart';
import '../../../core/providers/campus_provider.dart';
import '../../../core/theme/campus_colors.dart';
import '../../../core/theme/campus_typography.dart';
import '../../../shared/widgets/campus_badge.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'package:plaza/features/chat/providers/chat_provider.dart';
import 'package:plaza/features/chat/repositories/chat_repository.dart';
import 'package:plaza/features/chat/repositories/deal_repository.dart';
import 'package:plaza/features/favorites/providers/favorites_provider.dart';
import 'package:plaza/features/favorites/widgets/save_to_collection_sheet.dart';
import 'package:plaza/features/marketplace/providers/marketplace_provider.dart';
import 'package:plaza/features/marketplace/repositories/marketplace_repository.dart';
import 'package:plaza/shared/widgets/report_bottom_sheet.dart';
import 'package:plaza/shared/widgets/universal_share_sheet.dart';
import 'package:plaza/shared/widgets/plaza_button.dart';
import 'package:plaza/shared/widgets/plaza_badge.dart';
import 'package:plaza/shared/widgets/guest_prompt_sheet.dart';
import 'package:plaza/shared/widgets/video_tour_player.dart';
import 'edit_marketplace_screen.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../shared/utils/plaza_share_formatter.dart';
import '../models/marketplace_listing.dart';
import 'package:plaza/core/services/funnel_tracker.dart';
import 'package:plaza/features/monetization/widgets/boost_listing_bottom_sheet.dart';

class MarketplaceDetailScreen extends ConsumerStatefulWidget {
  final MarketplaceListing listing;

  const MarketplaceDetailScreen({
    super.key,
    required this.listing,
  });

  @override
  ConsumerState<MarketplaceDetailScreen> createState() => _MarketplaceDetailScreenState();
}

class _MarketplaceDetailScreenState extends ConsumerState<MarketplaceDetailScreen> {
  int _currentPhotoIndex = 0;
  bool _headerShowingVideo = false;
  late final PageController _photoPageController = PageController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    FunnelTracker.track(
      'item_view',
      listingId: widget.listing.id,
      listingType: 'marketplace',
      metadata: {'price': widget.listing.price, 'category': widget.listing.category},
    );
  }

  @override
  void dispose() {
    _photoPageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _shareListing(BuildContext context) {
    HapticFeedback.lightImpact();
    final deepLink = '${AppConstants.webAppUrl}/marketplace/${widget.listing.id}';
    final formattedMessage = PlazaShareFormatter.formatMarketplace(
      title: widget.listing.title,
      price: widget.listing.price,
      condition: widget.listing.condition.replaceAll('_', ' '),
      deepLink: deepLink,
    );

    UniversalShareSheet.show(
      context,
      title: widget.listing.title,
      subtitle: '${PlazaCurrency.format(widget.listing.price)} • Condition: ${widget.listing.condition.replaceAll('_', ' ').toUpperCase()}',
      categoryLabel: 'Marketplace Item',
      categoryColor: Colors.amber.shade700,
      imageUrl: widget.listing.photos.isNotEmpty ? widget.listing.photos.first : null,
      deepLink: deepLink,
      shareText: formattedMessage,
    );
  }

  void _showOwnerOptions(BuildContext context) {
    HapticFeedback.mediumImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: isDark ? Colors.grey.shade900 : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Manage Your Item', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                const SizedBox(height: 16),
                ListTile(
                  leading: const Icon(Icons.check_circle_outline_rounded, color: Colors.green),
                  title: const Text('Mark as Sold', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Remove from active search feed'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await ref.read(marketplaceRepositoryProvider).updateListingStatus(widget.listing.id, 'sold');
                    ref.invalidate(marketplaceListingsProvider);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Item marked as Sold!'), backgroundColor: Colors.green),
                      );
                      context.pop();
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.inventory_2_outlined, color: Colors.blue),
                  title: const Text('View in My Listings', style: TextStyle(fontWeight: FontWeight.bold)),
                  onTap: () {
                    Navigator.pop(ctx);
                    context.push('/my-listings');
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showMakeOfferDialog(BuildContext context) {
    final user = ref.read(authUserProvider).value;
    if (user == null) {
      GuestPromptSheet.show(
        context,
        actionTitle: 'Sign in to Make Offer',
        message: 'Sign in or create an account to propose a deal to the seller.',
      );
      return;
    }

    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);
    final askingPrice = widget.listing.price;
    final suggestedPrices = [
      (askingPrice * 0.90).round(),
      (askingPrice * 0.85).round(),
      (askingPrice * 0.80).round(),
    ];

    final offerController = TextEditingController(text: suggestedPrices.first.toString());
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              padding: EdgeInsets.fromLTRB(24, 20, 24, MediaQuery.of(context).viewInsets.bottom + 24),
              decoration: BoxDecoration(
                color: isDark ? Colors.grey.shade900 : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              ),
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
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: plaza.accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.local_offer_rounded, color: plaza.accent, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Make an Offer', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                            Text('Asking: ${currencyFormatter.format(askingPrice)}', style: TextStyle(color: plaza.textSecondary, fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text('Quick Discount', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: plaza.textSecondary)),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: suggestedPrices.map((p) {
                        final discountPct = (((askingPrice - p) / askingPrice) * 100).round();
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            avatar: Text('-$discountPct%', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                            label: Text(currencyFormatter.format(p)),
                            labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                            onPressed: () {
                              setModalState(() {
                                offerController.text = p.toString();
                              });
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: offerController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                    decoration: InputDecoration(
                      prefixText: '₦ ',
                      prefixStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: plaza.accent),
                      labelText: 'Your Offer Price',
                      hintText: 'Enter price',
                      filled: true,
                      fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey.shade100,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              final amount = double.tryParse(offerController.text.trim());
                              if (amount == null || amount <= 0) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Please enter a valid offer amount.')),
                                );
                                return;
                              }

                              final user = ref.read(authUserProvider).value;
                              if (user == null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Please sign in to make an offer.')),
                                );
                                return;
                              }

                              if (user.id == widget.listing.sellerId) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('You cannot make an offer on your own listing.')),
                                );
                                return;
                              }

                              setModalState(() => isSubmitting = true);
                              HapticFeedback.mediumImpact();

                              try {
                                final photoUrl = widget.listing.photos.isNotEmpty ? widget.listing.photos.first : '';
                                final convId = await ref.read(startChatControllerProvider.notifier).startChat(
                                      listingId: widget.listing.id,
                                      listingType: 'marketplace',
                                      ownerId: widget.listing.sellerId,
                                      initialMessage: '[INQUIRY:marketplace|${widget.listing.id}|${widget.listing.title}|₦${widget.listing.price}|$photoUrl]',
                                    );

                                if (convId != null) {
                                  // Create the official offer record in Supabase offers table
                                  await ref.read(dealRepositoryProvider).createOffer(
                                        conversationId: convId,
                                        listingId: widget.listing.id,
                                        listingType: 'marketplace',
                                        buyerId: user.id,
                                        sellerId: widget.listing.sellerId,
                                        amount: amount,
                                      );

                                  // Send friendly chat offer message
                                  await ref.read(chatRepositoryProvider).sendMessage(
                                        convId,
                                        user.id,
                                        '💬 I have sent you an offer of ${currencyFormatter.format(amount)} for ${widget.listing.title}.',
                                      );

                                  FunnelTracker.track(
                                    'offer_sent',
                                    listingId: widget.listing.id,
                                    listingType: 'marketplace',
                                    metadata: {'offer_amount': amount, 'asking_price': widget.listing.price},
                                  );

                                  if (ctx.mounted) Navigator.pop(ctx);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('✅ Offer of ${currencyFormatter.format(amount)} sent to seller!'),
                                        backgroundColor: Colors.green,
                                      ),
                                    );
                                    context.push('/chat/$convId', extra: widget.listing.title);
                                  }
                                }
                              } catch (e) {
                                if (ctx.mounted) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(content: Text('Error making offer: $e'), backgroundColor: Colors.red),
                                  );
                                }
                              } finally {
                                setModalState(() => isSubmitting = false);
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: plaza.accent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      icon: isSubmitting
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.send_rounded, size: 18),
                      label: Text(
                        isSubmitting ? 'Sending Offer...' : 'Send Offer to Seller',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final plaza = context.plaza;
    final isSold = widget.listing.status == 'sold';

    final screenHeight = MediaQuery.of(context).size.height;
    final headerHeight = screenHeight * 0.42;

    return Scaffold(
      backgroundColor: plaza.bg,
      body: Stack(
        children: [
          // ── Scrollable Body ──
          CustomScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(),
            slivers: [
              // Image Header (Parallax Hero)
              SliverToBoxAdapter(
                child: SizedBox(
                  height: headerHeight,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Photo Slider or Video Player
                      if (_headerShowingVideo && widget.listing.videoUrl != null && widget.listing.videoUrl!.isNotEmpty)
                        VideoTourPlayer(
                          videoUrl: widget.listing.videoUrl!,
                          posterUrl: widget.listing.photos.isNotEmpty ? widget.listing.photos.first : null,
                          autoPlay: true,
                        )
                      else if (widget.listing.photos.isNotEmpty) ...[
                        PageView.builder(
                          controller: _photoPageController,
                          itemCount: widget.listing.photos.length,
                          onPageChanged: (index) => setState(() => _currentPhotoIndex = index),
                          itemBuilder: (context, index) {
                            return GestureDetector(
                              onTap: () => _openFullScreenGallery(index),
                              child: PlazaImage(
                                imageUrl: widget.listing.photos[index],
                                width: double.infinity,
                                height: double.infinity,
                                memCacheWidth: 1000,
                                category: PlazaImageCategory.marketplace,
                                fallbackLabel: widget.listing.title,
                              ),
                            );
                          },
                        ),
                        // Page indicator + Fullscreen button Pill
                        Positioned(
                          bottom: 24,
                          right: 16,
                          child: GestureDetector(
                            onTap: () => _openFullScreenGallery(_currentPhotoIndex),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.65), borderRadius: BorderRadius.circular(14)),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.fullscreen_rounded, color: Colors.white, size: 15),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${_currentPhotoIndex + 1} / ${widget.listing.photos.length}',
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ] else
                        Container(
                          color: isDark ? Colors.grey.shade900 : Colors.grey.shade200,
                          child: Icon(Icons.shopping_bag_rounded, size: 80, color: isDark ? Colors.grey.shade800 : Colors.grey.shade400),
                        ),

                      // Photos / Video Switcher Pill
                      if (widget.listing.videoUrl != null && widget.listing.videoUrl!.isNotEmpty)
                        Positioned(
                          bottom: 24,
                          left: 16,
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildMediaToggleChip(
                                  label: 'Photos',
                                  icon: Icons.photo_library_rounded,
                                  selected: !_headerShowingVideo,
                                  onTap: () => setState(() => _headerShowingVideo = false),
                                ),
                                _buildMediaToggleChip(
                                  label: 'Video',
                                  icon: Icons.videocam_rounded,
                                  selected: _headerShowingVideo,
                                  onTap: () => setState(() => _headerShowingVideo = true),
                                ),
                              ],
                            ),
                          ),
                        ),

                      // Bottom gradient overlay
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: Container(
                          height: 40,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                plaza.bg,
                              ],
                            ),
                          ),
                        ),
                      ),

                      // SOLD Overlay
                      if (isSold)
                        Container(
                          color: Colors.black.withValues(alpha: 0.65),
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                              decoration: BoxDecoration(
                                color: Colors.red.shade700,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 10),
                                ],
                              ),
                              child: const Text(
                                'THIS ITEM IS SOLD',
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: 2),
                              ),
                            ),
                          ),
                        ),

                      // Floating Top Controls
                      Positioned(
                        top: MediaQuery.of(context).padding.top + 8,
                        left: 16,
                        right: 16,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _buildGlassButton(Icons.arrow_back_ios_new_rounded, () => context.pop(), isDark),
                            Row(
                              children: [
                                _buildGlassButton(Icons.share_outlined, () => _shareListing(context), isDark),
                                const SizedBox(width: 8),
                                Consumer(
                                  builder: (context, ref, child) {
                                    final isFav = ref.watch(isFavoriteProvider(widget.listing.id));
                                    return _buildGlassButton(
                                      isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                      () {
                                        final user = ref.read(authUserProvider).value;
                                        if (user == null) {
                                          GuestPromptSheet.show(
                                            context,
                                            actionTitle: 'Sign in to Save Items',
                                            message: 'Save this marketplace item to your personal saved collection.',
                                          );
                                          return;
                                        }
                                        HapticFeedback.lightImpact();
                                        if (isFav) {
                                          ref.read(toggleFavoriteControllerProvider.notifier).toggle(widget.listing.id, 'marketplace', true);
                                        } else {
                                          SaveToCollectionSheet.show(context, widget.listing.id, 'marketplace');
                                        }
                                      },
                                      isDark,
                                      iconColor: isFav ? Colors.redAccent : null,
                                    );
                                  },
                                ),
                                const SizedBox(width: 8),
                                Consumer(
                                  builder: (context, ref, _) {
                                    final currentUser =
                                        ref.watch(userProfileProvider).value;
                                    final isOwner = currentUser?.id ==
                                        widget.listing.sellerId;
                                    return _buildGlassButton(
                                      isOwner
                                          ? Icons.more_vert_rounded
                                          : Icons.more_horiz_rounded,
                                      () {
                                        if (isOwner) {
                                          _showOwnerOptions(context);
                                        } else {
                                          ReportBottomSheet.show(
                                            context,
                                            targetId: widget.listing.id,
                                            targetType: 'marketplace',
                                            reportedUserId:
                                                widget.listing.sellerId,
                                          );
                                        }
                                      },
                                      isDark,
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Content Details Sheet
              SliverToBoxAdapter(
                child: Container(
                  color: plaza.bg,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.xl, 0, AppSpacing.xl, 130),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Title
                        Text(
                          widget.listing.title,
                          style: CampusTextStyles.headingLG(
                            color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Condition & Verification
                        Row(
                          children: [
                            CampusBadge(
                              label: widget.listing.condition.replaceAll('_', ' ').toUpperCase(),
                            ),
                            const SizedBox(width: 8),
                            const CampusBadge.verified(),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Safe Campus Meetup & 0% Fee Trust Banner
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: CampusColors.success.withValues(alpha: isDark ? 0.14 : 0.08),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: CampusColors.success.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.verified_user_rounded, color: CampusColors.success, size: 18),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      '0% Fee · Safe Campus Meetup',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12.5,
                                        color: CampusColors.success,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Inspect item in person at public campus spots (Permanent Site Library, North Gate, or Student Union) before paying.',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        height: 1.35,
                                        color: isDark ? Colors.white70 : const Color(0xFF332D27),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Location & Pickup Spot Card
                        if (widget.listing.locationText != null && widget.listing.locationText!.isNotEmpty)
                          Consumer(
                            builder: (context, ref, _) {
                              final activeCampus = ref.watch(activeCampusProvider);
                              final lat = widget.listing.latitude ??
                                  CampusConfig.resolveCoordinatesForText(widget.listing.locationText!, campus: activeCampus).latitude;
                              final lng = widget.listing.longitude ??
                                  CampusConfig.resolveCoordinatesForText(widget.listing.locationText!, campus: activeCampus).longitude;
                              final km = LocationUtils.distanceToCampusInKm(lat: lat, lng: lng, campus: activeCampus);
                              final commuteText = LocationUtils.formatCommuteGuidance(km);

                              return Container(
                                margin: const EdgeInsets.only(top: 4, bottom: AppSpacing.sm),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.grey.shade50,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(Icons.location_on_rounded, color: plaza.accent, size: 18),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            widget.listing.locationText!,
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        const Icon(Icons.directions_walk_rounded, color: Colors.blue, size: 16),
                                        const SizedBox(width: 6),
                                        Text(
                                          commuteText,
                                          style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.w600, fontSize: 12),
                                        ),
                                        const Spacer(),
                                        TextButton(
                                          onPressed: () => context.go('/map'),
                                          style: TextButton.styleFrom(
                                            visualDensity: VisualDensity.compact,
                                            padding: const EdgeInsets.symmetric(horizontal: 8),
                                          ),
                                          child: const Text('View on Map', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        const SizedBox(height: AppSpacing.lg),

                        const Divider(height: 1),
                        const SizedBox(height: AppSpacing.lg),

                        // Seller Profile Snippet
                        Consumer(
                          builder: (context, ref, child) {
                            final sellerProfileAsync = ref.watch(userProfileByIdProvider(widget.listing.sellerId));
                            return sellerProfileAsync.when(
                              data: (profile) => InkWell(
                                onTap: () => context.push('/public-profile/${widget.listing.sellerId}'),
                                borderRadius: BorderRadius.circular(16),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 6.0),
                                  child: Row(
                                    children: [
                                      PlazaAvatar(
                                        avatarUrl: profile?.avatarUrl,
                                        name: profile?.fullName,
                                        radius: 24,
                                        isVerified: profile?.isVerified ?? false,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Sold by ${profile?.fullName ?? 'Campus Student'}',
                                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                                            ),
                                            Text(
                                              'Verified Student · Active seller',
                                              style: TextStyle(color: plaza.textSecondary, fontSize: 11),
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
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _buildInfoTag(Icons.category_rounded, widget.listing.category, isDark),
                            _buildInfoTag(Icons.handshake_outlined, 'Campus Handover', isDark, color: Colors.green),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xl),

                        // Description
                        if (widget.listing.description != null && widget.listing.description!.isNotEmpty) ...[
                          const Text('Item Description', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            widget.listing.description!,
                            style: theme.textTheme.bodyMedium?.copyWith(height: 1.6, color: isDark ? Colors.white70 : Colors.black87),
                          ),
                        ],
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
                      // Price
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                PlazaCurrency.format(widget.listing.price),
                                style: CampusTextStyles.price(
                                  color: isDark ? CampusColors.amberLight : CampusColors.amber,
                                ),
                              ),
                            ),
                            Text(isSold ? 'Sold' : 'Available', style: TextStyle(fontSize: 11, color: isSold ? Colors.red : Colors.green, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Action Buttons
                      Consumer(
                        builder: (context, ref, child) {
                          final chatState = ref.watch(startChatControllerProvider);
                          final currentUserId = ref.read(authUserProvider).value?.id;
                          final isOwner = currentUserId == widget.listing.sellerId;

                          if (isSold) {
                            return const PlazaBadge(
                              label: 'Sold Out',
                              style: PlazaBadgeStyle.neutral,
                            );
                          }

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
                                      listingType: 'marketplace',
                                      photoUrl: widget.listing.photos.isNotEmpty ? widget.listing.photos.first : null,
                                      currentPrice: widget.listing.price,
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
                                        builder: (context) => EditMarketplaceScreen(listing: widget.listing),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            );
                          }

                          return Row(
                            children: [
                              // Make Offer Button (Opens offer modal)
                              PlazaButton(
                                label: 'Make Offer',
                                icon: Icons.local_offer_outlined,
                                variant: PlazaButtonVariant.secondary,
                                expanded: false,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                onPressed: () => _showMakeOfferDialog(context),
                              ),
                              const SizedBox(width: 8),

                              // Message Button
                              PlazaButton(
                                label: 'Message',
                                icon: Icons.chat_bubble_rounded,
                                expanded: false,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                loading: chatState.isLoading,
                                onPressed: chatState.isLoading
                                    ? null
                                    : () async {
                                        final user = ref.read(authUserProvider).value;
                                        if (user == null) {
                                          GuestPromptSheet.show(
                                            context,
                                            actionTitle: 'Sign in to Message Seller',
                                            message: 'Sign in or create an account to chat directly with verified student sellers.',
                                          );
                                          return;
                                        }
                                        if (user.id == widget.listing.sellerId) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(content: Text('This is your own listing.')),
                                          );
                                          return;
                                        }

                                        HapticFeedback.mediumImpact();
                                        final photoUrl = widget.listing.photos.isNotEmpty ? widget.listing.photos.first : '';
                                        final convId = await ref.read(startChatControllerProvider.notifier).startChat(
                                              listingId: widget.listing.id,
                                              listingType: 'marketplace',
                                              ownerId: widget.listing.sellerId,
                                              initialMessage: '[INQUIRY:marketplace|${widget.listing.id}|${widget.listing.title}|₦${widget.listing.price}|$photoUrl]',
                                            );
                                        if (convId != null && context.mounted) {
                                          FunnelTracker.track(
                                            'chat_started',
                                            listingId: widget.listing.id,
                                            listingType: 'marketplace',
                                          );
                                          context.push('/chat/$convId', extra: widget.listing.title);
                                        } else if (context.mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(content: Text('Unable to connect to chat. Please try again.')),
                                          );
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

  Widget _buildMediaToggleChip({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: selected ? Colors.black : Colors.white),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.black : Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openFullScreenGallery(int initialIndex) {
    if (widget.listing.photos.isEmpty) return;
    HapticFeedback.lightImpact();
    final photos = widget.listing.photos;
    showDialog<void>(
      context: context,
      barrierColor: Colors.black,
      builder: (ctx) {
        int activeIndex = initialIndex;
        final controller = PageController(initialPage: initialIndex);
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Scaffold(
              backgroundColor: Colors.black,
              body: Stack(
                children: [
                  PageView.builder(
                    controller: controller,
                    itemCount: photos.length,
                    onPageChanged: (idx) => setDialogState(() => activeIndex = idx),
                    itemBuilder: (ctx, idx) {
                      return InteractiveViewer(
                        minScale: 1.0,
                        maxScale: 4.0,
                        child: Center(
                          child: PlazaImage(
                            imageUrl: photos[idx],
                            width: double.infinity,
                            height: double.infinity,
                            fit: BoxFit.contain,
                            memCacheWidth: 1600,
                            category: PlazaImageCategory.marketplace,
                            fallbackLabel: widget.listing.title,
                          ),
                        ),
                      );
                    },
                  ),
                  Positioned(
                    top: MediaQuery.of(ctx).padding.top + 12,
                    left: 16,
                    right: 16,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            '${activeIndex + 1} / ${photos.length}',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          style: IconButton.styleFrom(backgroundColor: Colors.black.withValues(alpha: 0.65)),
                          icon: const Icon(Icons.close_rounded, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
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
            width: 38,
            height: 38,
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
          Text(text, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: color ?? (isDark ? Colors.white70 : Colors.black87))),
        ],
      ),
    );
  }
}
