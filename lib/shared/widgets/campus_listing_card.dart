import 'package:flutter/material.dart';
import '../../core/theme/campus_colors.dart';
import '../../core/theme/campus_typography.dart';
import '../../core/theme/campus_shadows.dart';
import '../../core/theme/campus_spacing.dart';
import 'campus_badge.dart';
import 'plaza_image.dart';
import 'keep_alive_wrapper.dart';

/// Campus UI — Large Listing Card
///
/// Used in: Housing feed, Marketplace feed, Events feed.
/// Features: hero photo, price tag, category badge, save button, verified badge.
class CampusListingCard extends StatelessWidget {
  const CampusListingCard({
    super.key,
    required this.imageUrl,
    required this.title,
    required this.price,
    this.pricePeriod,
    this.location,
    this.isVerified = false,
    this.isSaved = false,
    this.isSold = false,
    this.badge,
    this.onTap,
    this.onSave,
    this.aspectRatio = 4 / 3,
    this.category = PlazaImageCategory.generic,
  });

  final String imageUrl;
  final String title;
  final String price;

  /// Optional period suffix e.g. "/ yr", "/ session"
  final String? pricePeriod;
  final String? location;
  final bool isVerified;
  final bool isSaved;
  final bool isSold;

  /// Category for branded placeholder fallback
  final PlazaImageCategory category;

  /// Optional top-left badge (e.g. "New", "Featured")
  final String? badge;
  final VoidCallback? onTap;
  final VoidCallback? onSave;
  final double aspectRatio;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return KeepAliveWrapper(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(CampusRadius.xl),
          boxShadow: isDark ? CampusShadows.cardDark : CampusShadows.card,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(CampusRadius.xl),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // ── Hero Image ──────────────────────────────────────────────
                  _HeroImage(
                    imageUrl: imageUrl,
                    title: title,
                    category: category,
                    aspectRatio: aspectRatio,
                    isSold: isSold,
                    badge: badge,
                    isVerified: isVerified,
                    isSaved: isSaved,
                    onSave: onSave,
                    isDark: isDark,
                  ),
                  // ── Info Row ────────────────────────────────────────────────
                  _InfoSection(
                    title: title,
                    price: price,
                    pricePeriod: pricePeriod,
                    location: location,
                    isDark: isDark,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroImage extends StatelessWidget {
  const _HeroImage({
    required this.imageUrl,
    required this.title,
    required this.category,
    required this.aspectRatio,
    required this.isSold,
    required this.isVerified,
    required this.isSaved,
    required this.isDark,
    this.badge,
    this.onSave,
  });

  final String imageUrl;
  final String title;
  final PlazaImageCategory category;
  final double aspectRatio;
  final bool isSold;
  final bool isVerified;
  final bool isSaved;
  final bool isDark;
  final String? badge;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Photo with Cloudinary compression, memCache limit and branded fallbacks
          PlazaImage(
            imageUrl: imageUrl,
            fit: BoxFit.cover,
            memCacheWidth: 500,
            category: category,
            fallbackLabel: title,
          ),

          // Bottom gradient
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.5, 1.0],
                  colors: [Colors.transparent, Color(0xCC000000)],
                ),
              ),
            ),
          ),

          // SOLD overlay
          if (isSold)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withAlpha(140),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    decoration: BoxDecoration(
                      color: CampusColors.amber,
                      borderRadius: BorderRadius.circular(CampusRadius.sm),
                    ),
                    child: Text(
                      'SOLD',
                      style: CampusTextStyles.labelLG(color: CampusColors.onAmber)
                          .copyWith(letterSpacing: 3, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
            ),

          // Top-left badge
          if (badge != null)
            Positioned(
              top: 10,
              left: 10,
              child: CampusBadge(label: badge!),
            ),

          // Top-right save button
          if (onSave != null)
            Positioned(
              top: 8,
              right: 8,
              child: _SaveButton(isSaved: isSaved, onSave: onSave!),
            ),

          // Bottom verified badge
          if (isVerified)
            Positioned(
              bottom: 10,
              left: 10,
              child: const CampusBadge.verified(),
            ),
        ],
      ),
    );
  }
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.isSaved, required this.onSave});

  final bool isSaved;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onSave,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.black.withAlpha(100),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withAlpha(40)),
        ),
        child: Icon(
          isSaved ? Icons.bookmark : Icons.bookmark_outline,
          color: isSaved ? CampusColors.amberLight : Colors.white,
          size: 18,
        ),
      ),
    );
  }
}

class _InfoSection extends StatelessWidget {
  const _InfoSection({
    required this.title,
    required this.price,
    required this.isDark,
    this.pricePeriod,
    this.location,
  });

  final String title;
  final String price;
  final String? pricePeriod;
  final String? location;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final Color bg = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final Color titleColor = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final Color subColor = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final Color amber = isDark ? CampusColors.amberLight : CampusColors.amber;

    return Container(
      color: bg,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: CampusTextStyles.headingMD(color: titleColor),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(
                price.startsWith('₦') ? price : '₦$price',
                style: CampusTextStyles.price(color: amber),
              ),
              if (pricePeriod != null)
                Text(
                  ' $pricePeriod',
                  style: CampusTextStyles.bodySM(color: subColor),
                ),
              if (location != null) ...[
                const SizedBox(width: 4),
                const Spacer(),
                Icon(Icons.location_on_outlined, size: 12, color: subColor),
                const SizedBox(width: 2),
                Flexible(
                  child: Text(
                    location!,
                    style: CampusTextStyles.bodySM(color: subColor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
