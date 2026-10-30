import 'package:flutter/material.dart';
import '../../core/theme/campus_colors.dart';
import '../../core/theme/campus_typography.dart';

/// Campus UI — Section Header with optional "See all" action
///
/// Usage:
/// ```dart
/// CampusSectionHeader(title: 'Featured Hostels', onSeeAll: () {})
/// CampusSectionHeader(title: 'Trending', useSerifTitle: false)
/// ```
class CampusSectionHeader extends StatelessWidget {
  const CampusSectionHeader({
    super.key,
    required this.title,
    this.onSeeAll,
    this.seeAllLabel = 'See all',
    this.useSerifTitle = true,
    this.padding,
  });

  final String title;
  final VoidCallback? onSeeAll;
  final String seeAllLabel;

  /// Uses Instrument Serif if true (default), DM Sans bold if false
  final bool useSerifTitle;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color titleColor = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final Color amberColor = isDark ? CampusColors.amberLight : CampusColors.amber;

    return Padding(
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: useSerifTitle
                ? Text(
                    title,
                    style: CampusTextStyles.sectionTitle(color: titleColor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  )
                : Text(
                    title,
                    style: CampusTextStyles.headingLG(color: titleColor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
          ),
          if (onSeeAll != null)
            GestureDetector(
              onTap: onSeeAll,
              child: Row(
                children: [
                  Text(seeAllLabel, style: CampusTextStyles.labelLG(color: amberColor)),
                  const SizedBox(width: 2),
                  Icon(Icons.arrow_forward, size: 14, color: amberColor),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
