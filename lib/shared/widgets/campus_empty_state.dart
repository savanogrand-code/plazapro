import 'package:flutter/material.dart';
import '../../core/theme/campus_colors.dart';
import '../../core/theme/campus_typography.dart';
import 'campus_button.dart';

/// Campus UI — Empty State Component
///
/// Shows icon/illustration, heading, body text and optional CTA.
class CampusEmptyState extends StatelessWidget {
  const CampusEmptyState({
    super.key,
    required this.title,
    this.body,
    this.icon,
    this.ctaLabel,
    this.onCta,
  });

  final String title;
  final String? body;
  final IconData? icon;
  final String? ctaLabel;
  final VoidCallback? onCta;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color titleColor = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final Color bodyColor = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final Color iconBg = isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Icon circle
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: iconBg,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon ?? Icons.inbox_outlined,
                size: 36,
                color: isDark ? CampusColors.textTertiaryDark : CampusColors.textTertiary,
              ),
            ),
            const SizedBox(height: 20),

            // Title
            Text(
              title,
              style: CampusTextStyles.headingLG(color: titleColor),
              textAlign: TextAlign.center,
            ),

            // Body
            if (body != null) ...[
              const SizedBox(height: 8),
              Text(
                body!,
                style: CampusTextStyles.bodyMD(color: bodyColor),
                textAlign: TextAlign.center,
              ),
            ],

            // CTA
            if (ctaLabel != null && onCta != null) ...[
              const SizedBox(height: 24),
              CampusButton(label: ctaLabel!, onTap: onCta, expand: false),
            ],
          ],
        ),
      ),
    );
  }
}

/// Campus UI — Error View
class CampusErrorView extends StatelessWidget {
  const CampusErrorView({
    super.key,
    this.message = 'Something went wrong',
    this.onRetry,
  });

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return CampusEmptyState(
      title: 'Oops!',
      body: message,
      icon: Icons.wifi_off_outlined,
      ctaLabel: onRetry != null ? 'Try again' : null,
      onCta: onRetry,
    );
  }
}
