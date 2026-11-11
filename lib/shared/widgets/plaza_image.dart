import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/cloudinary_url_helper.dart';
import '../../core/providers/light_mode_provider.dart';
import 'plaza_skeleton.dart';

enum PlazaImageCategory {
  housing,
  marketplace,
  service,
  event,
  academic,
  food,
  avatar,
  generic,
}

/// Plaza Design System — Unified Production Image Component
///
/// Features Cloudinary auto-optimization, adaptive low-data compression,
/// memory-bounded decoding, and warm branded fallbacks.
class PlazaImage extends ConsumerWidget {
  const PlazaImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.category = PlazaImageCategory.generic,
    this.fallbackIcon,
    this.fallbackLabel,
    this.memCacheWidth = 350,
    this.memCacheHeight,
    this.heroTag,
  });

  final String? imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final PlazaImageCategory category;
  final IconData? fallbackIcon;
  final String? fallbackLabel;
  final int? memCacheWidth;
  final int? memCacheHeight;
  final String? heroTag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSuperLight = ref.watch(superLightModeProvider);
    final targetMemWidth = isSuperLight
        ? (width != null ? (width! * 1.2).toInt().clamp(100, 260) : 240)
        : (memCacheWidth ?? 350);

    final validUrl = CloudinaryUrl.isValid(imageUrl)
        ? CloudinaryUrl.optimized(imageUrl!, width: targetMemWidth, ecoMode: isSuperLight)
        : null;

    Widget content;

    if (validUrl == null) {
      content = _buildBrandedFallback(context);
    } else {
      content = Container(
        color: context.plaza.surfaceAltColor,
        child: RepaintBoundary(
          child: CachedNetworkImage(
            imageUrl: validUrl,
            width: width,
            height: height,
            fit: fit,
            useOldImageOnUrlChange: true,
            memCacheWidth: kIsWeb ? null : targetMemWidth,
            memCacheHeight: kIsWeb ? null : memCacheHeight,
            fadeInDuration: isSuperLight ? Duration.zero : const Duration(milliseconds: 120),
            fadeOutDuration: isSuperLight ? Duration.zero : const Duration(milliseconds: 80),
            placeholder: (context, url) => _buildLoadingSkeleton(context, isSuperLight: isSuperLight),
            errorWidget: (context, url, error) => _buildBrandedFallback(context),
          ),
        ),
      );
    }

    if (heroTag != null && heroTag!.isNotEmpty) {
      content = Hero(tag: heroTag!, child: content);
    }

    if (borderRadius != null) {
      content = ClipRRect(
        borderRadius: borderRadius!,
        child: content,
      );
    }

    return SizedBox(
      width: width,
      height: height,
      child: content,
    );
  }

  Widget _buildLoadingSkeleton(BuildContext context, {bool isSuperLight = false}) {
    if (isSuperLight) {
      return Container(
        width: width,
        height: height,
        color: context.plaza.surfaceAltColor,
      );
    }
    return Container(
      width: width,
      height: height,
      color: context.plaza.surfaceAltColor,
      child: PlazaSkeleton(
        width: width ?? double.infinity,
        height: height ?? double.infinity,
        radius: 0,
      ),
    );
  }

  Widget _buildBrandedFallback(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final plaza = context.plaza;

    final IconData icon = fallbackIcon ?? _resolveCategoryIcon();

    final showLabel = (height == null || height! >= 90) &&
        (width == null || width! >= 110);

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF161514) : const Color(0xFFF5EFEB),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF1E1C1A), const Color(0xFF141312)]
              : [const Color(0xFFFAF6F0), const Color(0xFFEFE8DE)],
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Subtle warm decorative background emblem
          Positioned(
            right: -12,
            bottom: -12,
            child: Icon(
              icon,
              size: (height != null && height! < 120) ? 60 : 100,
              color: plaza.accent.withValues(alpha: isDark ? 0.04 : 0.06),
            ),
          ),

          // Central icon and badge
          Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: plaza.accent.withValues(alpha: isDark ? 0.15 : 0.10),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: plaza.accent.withValues(alpha: isDark ? 0.25 : 0.18),
                    width: 1,
                  ),
                ),
                child: Icon(
                  icon,
                  size: (height != null && height! < 90) ? 18 : 26,
                  color: plaza.accent,
                ),
              ),
              if (showLabel) ...[
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    fallbackLabel ?? _resolveCategoryLabel(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: plaza.textSecondary.withValues(alpha: 0.8),
                      letterSpacing: 0.4,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  IconData _resolveCategoryIcon() {
    switch (category) {
      case PlazaImageCategory.housing:
        return Icons.apartment_rounded;
      case PlazaImageCategory.marketplace:
        return Icons.shopping_bag_outlined;
      case PlazaImageCategory.service:
        return Icons.handyman_outlined;
      case PlazaImageCategory.event:
        return Icons.celebration_rounded;
      case PlazaImageCategory.academic:
        return Icons.menu_book_rounded;
      case PlazaImageCategory.food:
        return Icons.restaurant_rounded;
      case PlazaImageCategory.avatar:
        return Icons.person_rounded;
      case PlazaImageCategory.generic:
        return Icons.image_outlined;
    }
  }

  String _resolveCategoryLabel() {
    switch (category) {
      case PlazaImageCategory.housing:
        return 'Campus Hostel';
      case PlazaImageCategory.marketplace:
        return 'Campus Market Item';
      case PlazaImageCategory.service:
        return 'Student Service';
      case PlazaImageCategory.event:
        return 'Campus Event';
      case PlazaImageCategory.academic:
        return 'Academics Handout';
      case PlazaImageCategory.food:
        return 'Campus Meal';
      case PlazaImageCategory.avatar:
        return 'Student';
      case PlazaImageCategory.generic:
        return 'Plaza Campus';
    }
  }
}
