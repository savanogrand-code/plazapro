import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/cloudinary_url_helper.dart';

/// Plaza Design System — Unified Production Avatar Component
///
/// Handles student profile avatars with face-detection Cloudinary crops,
/// fallback initials with deterministic campus theme colors, and optional
/// verified checkmark badges.
class PlazaAvatar extends StatelessWidget {
  const PlazaAvatar({
    super.key,
    this.avatarUrl,
    this.name,
    this.radius = 20,
    this.isVerified = false,
    this.showBorder = true,
    this.borderColor,
    this.onTap,
  });

  final String? avatarUrl;
  final String? name;
  final double radius;
  final bool isVerified;
  final bool showBorder;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final diameter = radius * 2;
    final validUrl = CloudinaryUrl.isValid(avatarUrl)
        ? CloudinaryUrl.avatar(avatarUrl!, size: (diameter * 2).toInt())
        : null;

    final border = showBorder
        ? Border.all(
            color: borderColor ??
                (isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : plaza.accent.withValues(alpha: 0.35)),
            width: radius > 24 ? 2.0 : 1.5,
          )
        : null;

    Widget avatarWidget;

    if (validUrl != null) {
      final cachePx = (diameter * 2).toInt().clamp(60, 240);
      avatarWidget = CachedNetworkImage(
        imageUrl: validUrl,
        width: diameter,
        height: diameter,
        memCacheWidth: cachePx,
        memCacheHeight: cachePx,
        fit: BoxFit.cover,
        fadeInDuration: const Duration(milliseconds: 200),
        placeholder: (context, url) => Container(
          width: diameter,
          height: diameter,
          color: plaza.surfaceAltColor,
          child: Center(
            child: SizedBox(
              width: radius * 0.7,
              height: radius * 0.7,
              child: CircularProgressIndicator(
                strokeWidth: 1.5,
                color: plaza.accent,
              ),
            ),
          ),
        ),
        errorWidget: (context, url, error) => _buildInitials(context, isDark, plaza),
      );
    } else {
      avatarWidget = _buildInitials(context, isDark, plaza);
    }

    Widget root = Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: border,
      ),
      clipBehavior: Clip.antiAlias,
      child: avatarWidget,
    );

    if (isVerified) {
      final badgeSize = (radius * 0.7).clamp(14.0, 22.0);
      root = Stack(
        clipBehavior: Clip.none,
        children: [
          root,
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              width: badgeSize,
              height: badgeSize,
              decoration: BoxDecoration(
                color: const Color(0xFF10B981), // Emerald verified
                shape: BoxShape.circle,
                border: Border.all(
                  color: isDark ? const Color(0xFF121212) : Colors.white,
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 3,
                  ),
                ],
              ),
              child: Icon(
                Icons.check_rounded,
                size: badgeSize * 0.65,
                color: Colors.white,
              ),
            ),
          ),
        ],
      );
    }

    if (onTap != null) {
      return GestureDetector(
        onTap: onTap,
        child: root,
      );
    }

    return root;
  }

  Widget _buildInitials(BuildContext context, bool isDark, PlazaThemeExtension plaza) {
    final initials = _getInitials(name);
    final diameter = radius * 2;

    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF26221E) : const Color(0xFFF3ECE3),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(
          initials,
          style: TextStyle(
            fontSize: radius * 0.75,
            fontWeight: FontWeight.w800,
            color: plaza.accent,
            letterSpacing: -0.5,
          ),
        ),
      ),
    );
  }

  String _getInitials(String? fullName) {
    if (fullName == null || fullName.trim().isEmpty) return 'P';
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts[0][0].toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }
}
