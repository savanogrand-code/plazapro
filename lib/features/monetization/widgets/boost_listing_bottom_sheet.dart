import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/cloudinary_url_helper.dart';
import '../../../shared/widgets/paystack_checkout_sheet.dart';
import '../../../shared/widgets/plaza_button.dart';
import '../../housing/providers/housing_provider.dart';
import '../../marketplace/providers/marketplace_provider.dart';
import '../../profile/screens/my_listings_screen.dart';

class BoostTier {
  final int days;
  final int price;
  final String title;
  final String tag;
  final String description;
  final IconData icon;

  const BoostTier({
    required this.days,
    required this.price,
    required this.title,
    required this.tag,
    required this.description,
    required this.icon,
  });
}

const kBoostTiers = [
  BoostTier(
    days: 3,
    price: 500,
    title: '3-Day Spotlight',
    tag: 'Quick Surge',
    description: 'Instant bump to the top of category feeds & search results.',
    icon: Icons.flash_on_rounded,
  ),
  BoostTier(
    days: 7,
    price: 1000,
    title: '7-Day Premium',
    tag: 'Most Popular',
    description: '1-week spotlight badge, top feed placement & 5x seller clicks.',
    icon: Icons.star_rounded,
  ),
  BoostTier(
    days: 14,
    price: 1800,
    title: '14-Day Pro VIP',
    tag: 'Best Value',
    description: 'Maximum campus visibility, pinned badge & priority recommendations.',
    icon: Icons.workspace_premium_rounded,
  ),
];

class BoostListingBottomSheet extends ConsumerStatefulWidget {
  final String listingId;
  final String listingTitle;
  final String listingType; // 'housing' or 'marketplace'
  final String? photoUrl;
  final int? currentPrice;

  const BoostListingBottomSheet({
    super.key,
    required this.listingId,
    required this.listingTitle,
    required this.listingType,
    this.photoUrl,
    this.currentPrice,
  });

  static Future<bool?> show(
    BuildContext context, {
    required String listingId,
    required String listingTitle,
    required String listingType,
    String? photoUrl,
    int? currentPrice,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => BoostListingBottomSheet(
        listingId: listingId,
        listingTitle: listingTitle,
        listingType: listingType,
        photoUrl: photoUrl,
        currentPrice: currentPrice,
      ),
    );
  }

  @override
  ConsumerState<BoostListingBottomSheet> createState() => _BoostListingBottomSheetState();
}

class _BoostListingBottomSheetState extends ConsumerState<BoostListingBottomSheet> {
  int _selectedTierIndex = 1; // Default to 7-Day Premium
  bool _isProcessing = false;

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);
    final selectedTier = kBoostTiers[_selectedTierIndex];

    return Container(
      padding: EdgeInsets.only(
        top: 16,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: BoxDecoration(
        color: plaza.surfaceColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.15),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Handle bar
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: plaza.textSecondary.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Title and Close
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: plaza.accent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.bolt_rounded, color: plaza.accent, size: 22),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Boost Your Listing',
                            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
                          ),
                          Text(
                            'Reach up to 10x more verified students',
                            style: TextStyle(color: plaza.textSecondary, fontSize: 12),
                          ),
                        ],
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 22),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // Listing Preview Compact Card
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isDark ? Colors.white10 : Colors.black12,
                  ),
                ),
                child: Row(
                  children: [
                    if (widget.photoUrl != null && widget.photoUrl!.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: CachedNetworkImage(
                          imageUrl: CloudinaryUrl.thumbnail(widget.photoUrl!),
                          width: 52,
                          height: 52,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Container(color: Colors.grey.shade300),
                          errorWidget: (context, url, err) => Container(
                            color: Colors.grey.shade300,
                            child: const Icon(Icons.inventory_2_rounded, color: Colors.grey, size: 24),
                          ),
                        ),
                      )
                    else
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: plaza.accent.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          widget.listingType == 'housing' ? Icons.house_rounded : Icons.shopping_bag_rounded,
                          color: plaza.accent,
                        ),
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.listingTitle,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            widget.currentPrice != null
                                ? currencyFormatter.format(widget.currentPrice)
                                : widget.listingType.toUpperCase(),
                            style: TextStyle(
                              color: plaza.accent,
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Tier Selector Title
              const Text(
                'Select Promotion Tier',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
              ),
              const SizedBox(height: AppSpacing.sm),

              // Tiers
              ...List.generate(kBoostTiers.length, (index) {
                final tier = kBoostTiers[index];
                final isSelected = index == _selectedTierIndex;

                return GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _selectedTierIndex = index);
                  },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? (isDark ? plaza.accent.withValues(alpha: 0.15) : plaza.accent.withValues(alpha: 0.08))
                          : (isDark ? Colors.white.withValues(alpha: 0.03) : Colors.white),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected ? plaza.accent : (isDark ? Colors.white12 : Colors.black12),
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? plaza.accent
                                : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            tier.icon,
                            color: isSelected ? Colors.white : plaza.textSecondary,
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
                                    tier.title,
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: index == 1
                                          ? AppColors.warning.withValues(alpha: 0.2)
                                          : (index == 2
                                              ? AppColors.success.withValues(alpha: 0.2)
                                              : plaza.surfaceAltColor),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      tier.tag,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: index == 1
                                            ? AppColors.warning
                                            : (index == 2 ? AppColors.success : plaza.textSecondary),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                tier.description,
                                style: TextStyle(color: plaza.textSecondary, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          currencyFormatter.format(tier.price),
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                            color: isSelected
                                ? plaza.accent
                                : (isDark ? Colors.white : Colors.black87),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: AppSpacing.md),

              // CTA Button
              PlazaButton(
                label: _isProcessing
                    ? 'Processing...'
                    : 'Boost for ${currencyFormatter.format(selectedTier.price)}',
                icon: Icons.rocket_launch_rounded,
                loading: _isProcessing,
                onPressed: _isProcessing ? null : () => _handleBoost(selectedTier),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleBoost(BoostTier tier) async {
    setState(() => _isProcessing = true);
    HapticFeedback.mediumImpact();

    try {
      final verifyResult = await PaystackCheckoutSheet.show(
        context,
        amount: tier.price,
        purpose: 'listing_bump',
        title: 'Listing Boost: ${tier.title}',
        subtitle: '${widget.listingTitle} (${tier.days} Days Spotlight)',
        metadata: {
          'listing_id': widget.listingId,
          'listing_type': widget.listingType,
          'bump_days': tier.days,
        },
      );

      if (!mounted) return;
      setState(() => _isProcessing = false);

      if (verifyResult != null && verifyResult.isSuccess) {
        // Refresh all listing feeds
        ref.invalidate(myHousingProvider);
        ref.invalidate(myMarketplaceProvider);
        ref.invalidate(featuredHousingProvider);
        ref.invalidate(trendingMarketplaceProvider);
        ref.invalidate(listingsProvider);
        ref.invalidate(paginatedHousingProvider);
        ref.invalidate(paginatedMarketplaceProvider);

        Navigator.of(context).pop(true);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            content: Row(
              children: [
                const Icon(Icons.rocket_launch_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '🚀 "${widget.listingTitle}" is now boosted for ${tier.days} days!',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.error,
          content: Text('Could not complete boost: $e'),
        ),
      );
    }
  }
}
