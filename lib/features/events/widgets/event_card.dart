import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_shadows.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../shared/widgets/plaza_image.dart';
import '../../../shared/widgets/plaza_avatar.dart';
import '../../../shared/widgets/keep_alive_wrapper.dart';
import '../models/event_model.dart';

class EventCard extends StatelessWidget {
  final CampusEvent event;

  const EventCard({super.key, required this.event});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final monthStr = DateFormat.MMM().format(event.eventDate).toUpperCase();
    final dayStr = DateFormat.d().format(event.eventDate);

    final cardBg = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final borderColor = isDark ? CampusColors.borderDark : CampusColors.border;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return KeepAliveWrapper(
      child: Container(
      margin: const EdgeInsets.only(bottom: CampusSpacing.lg),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(CampusRadius.xl),
        border: Border.all(color: borderColor),
        boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          context.push('/event/${event.id}', extra: event);
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Event Banner with Date Badge & Category Tag ──
            Stack(
              children: [
                PlazaImage(
                  imageUrl: event.bannerUrl,
                  height: 170,
                  width: double.infinity,
                  category: PlazaImageCategory.event,
                  fallbackLabel: event.title,
                ),
                // Gradient overlay
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.15),
                          Colors.black.withValues(alpha: 0.65),
                        ],
                      ),
                    ),
                  ),
                ),
                // Category Chip (Top Left)
                Positioned(
                  top: CampusSpacing.md,
                  left: CampusSpacing.md,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: CampusSpacing.md,
                      vertical: CampusSpacing.xs + 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(CampusRadius.full),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Text(
                      event.category.displayName,
                      style: CampusTextStyles.labelSM(color: Colors.white),
                    ),
                  ),
                ),
                // Date Badge (Top Right)
                Positioned(
                  top: CampusSpacing.md,
                  right: CampusSpacing.md,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: CampusSpacing.md,
                      vertical: CampusSpacing.xs + 2,
                    ),
                    decoration: BoxDecoration(
                      color: isDark ? CampusColors.surfaceDark : Colors.white,
                      borderRadius: BorderRadius.circular(CampusRadius.md),
                      border: Border.all(
                        color: isDark ? CampusColors.borderDark : CampusColors.border,
                      ),
                      boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          monthStr,
                          style: CampusTextStyles.labelSM(color: CampusColors.amber),
                        ),
                        Text(
                          dayStr,
                          style: CampusTextStyles.headingMD(
                            color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Price Pill (Bottom Right)
                Positioned(
                  bottom: CampusSpacing.md,
                  right: CampusSpacing.md,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: CampusSpacing.md,
                      vertical: CampusSpacing.xs + 2,
                    ),
                    decoration: BoxDecoration(
                      color: event.isFree ? CampusColors.success : CampusColors.amber,
                      borderRadius: BorderRadius.circular(CampusRadius.full),
                      boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
                    ),
                    child: Text(
                      event.isFree
                          ? 'FREE RSVP'
                          : 'From ${PlazaCurrency.format(event.regularPrice)}',
                      style: CampusTextStyles.labelSM(color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),

            // ── Event Information Section ──
            Padding(
              padding: const EdgeInsets.all(CampusSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    style: CampusTextStyles.headingMD(color: textPrimary),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: CampusSpacing.sm),

                  // Venue & Time Row
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, size: 15, color: CampusColors.amber),
                      const SizedBox(width: CampusSpacing.xs),
                      Expanded(
                        child: Text(
                          event.venue,
                          style: CampusTextStyles.bodySM(color: textSecondary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: CampusSpacing.xs),
                  Row(
                    children: [
                      Icon(Icons.access_time_rounded, size: 15, color: textSecondary),
                      const SizedBox(width: CampusSpacing.xs),
                      Text(
                        event.timeString ?? '4:00 PM',
                        style: CampusTextStyles.bodySM(color: textSecondary),
                      ),
                    ],
                  ),
                  const SizedBox(height: CampusSpacing.md),

                  // Organizer & Attendees Footer
                  Row(
                    children: [
                      PlazaAvatar(
                        avatarUrl: event.organizerAvatar,
                        name: event.organizerName,
                        radius: 12,
                      ),
                      const SizedBox(width: CampusSpacing.sm),
                      Expanded(
                        child: Text(
                          event.organizerName,
                          style: CampusTextStyles.labelMD(color: textSecondary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (event.attendeesCount > 0) ...[
                        Icon(Icons.people_alt_outlined, size: 14, color: textSecondary),
                        const SizedBox(width: CampusSpacing.xs),
                        Text(
                          '${event.attendeesCount} going',
                          style: CampusTextStyles.labelSM(color: textSecondary),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
}
