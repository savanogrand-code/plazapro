import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/shared/widgets/campus_empty_state.dart';
import 'package:plaza/shared/widgets/campus_skeleton.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/notification_item.dart';
import '../providers/notification_provider.dart';
import '../repositories/notification_repository.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final notificationsAsync = ref.watch(userNotificationsStreamProvider);
    final filter = ref.watch(notificationFilterProvider);
    final currentUserId = ref.watch(authUserProvider).value?.id;

    final bgColor = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final borderColor = isDark ? CampusColors.borderDark : CampusColors.border;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: Text(
          'Notifications',
          style: CampusTextStyles.displayMD(color: textPrimary),
        ),
        backgroundColor: bgColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: textPrimary),
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
        ),
        actions: [
          TextButton.icon(
            onPressed: currentUserId == null
                ? null
                : () {
                    HapticFeedback.lightImpact();
                    ref.read(notificationRepositoryProvider).markAllAsRead(currentUserId);
                  },
            icon: const Icon(Icons.done_all_rounded, size: 18, color: CampusColors.amber),
            label: Text(
              'Mark all read',
              style: CampusTextStyles.labelMD(color: CampusColors.amber),
            ),
          ),
          const SizedBox(width: CampusSpacing.xs),
        ],
      ),
      body: Column(
        children: [
          // Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg, vertical: CampusSpacing.sm),
            child: Row(
              children: [
                _buildFilterChip(context, ref, 'All', 'all', filter, isDark),
                const SizedBox(width: CampusSpacing.sm),
                _buildFilterChip(context, ref, 'Messages', 'chat', filter, isDark),
                const SizedBox(width: CampusSpacing.sm),
                _buildFilterChip(context, ref, 'Offers', 'offer', filter, isDark),
                const SizedBox(width: CampusSpacing.sm),
                _buildFilterChip(context, ref, 'Campus & System', 'system', filter, isDark),
              ],
            ),
          ),
          Divider(
            height: 1,
            color: isDark ? CampusColors.dividerDark : CampusColors.divider,
          ),

          // Notifications List
          Expanded(
            child: RefreshIndicator(
              color: CampusColors.amber,
              onRefresh: () async {
                ref.invalidate(userNotificationsStreamProvider);
              },
              child: notificationsAsync.when(
                data: (notifications) {
                  final filtered = notifications.where((n) {
                    if (filter == 'all') return true;
                    if (filter == 'system') {
                      return n.type == 'system' || n.type == 'verification' || n.type == 'listing_bump';
                    }
                    return n.type == filter;
                  }).toList();

                  if (filtered.isEmpty) {
                    return const SingleChildScrollView(
                      physics: AlwaysScrollableScrollPhysics(),
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 24, vertical: 80),
                        child: CampusEmptyState(
                          icon: Icons.notifications_none_rounded,
                          title: 'No Notifications Yet',
                          body: 'You\'ll receive real-time campus trade alerts, chat messages, and offer updates here.',
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(vertical: CampusSpacing.sm),
                    itemCount: filtered.length,
                    separatorBuilder: (context, index) => Divider(
                      height: 1,
                      color: borderColor,
                      indent: 68,
                    ),
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      return _NotificationTile(item: item);
                    },
                  );
                },
                loading: () => ListView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg, vertical: CampusSpacing.md),
                  itemCount: 6,
                  itemBuilder: (_, _) => const Padding(
                    padding: EdgeInsets.only(bottom: CampusSpacing.md),
                    child: CampusSkeleton(height: 72, borderRadius: CampusRadius.lg),
                  ),
                ),
                error: (err, _) => Center(
                  child: Text('Error loading notifications: $err', style: CampusTextStyles.bodyMD(color: CampusColors.error)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(
    BuildContext context,
    WidgetRef ref,
    String label,
    String filterValue,
    String activeFilter,
    bool isDark,
  ) {
    final isSelected = activeFilter == filterValue;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        ref.read(notificationFilterProvider.notifier).state = filterValue;
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md, vertical: CampusSpacing.xs + 2),
        decoration: BoxDecoration(
          color: isSelected
              ? CampusColors.amber
              : (isDark ? CampusColors.surfaceDark : CampusColors.surface),
          borderRadius: BorderRadius.circular(CampusRadius.full),
          border: Border.all(
            color: isSelected
                ? CampusColors.amber
                : (isDark ? CampusColors.borderDark : CampusColors.border),
          ),
        ),
        child: Text(
          label,
          style: CampusTextStyles.labelMD(
            color: isSelected
                ? Colors.white
                : (isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary),
          ),
        ),
      ),
    );
  }
}

class _NotificationTile extends ConsumerWidget {
  final NotificationItem item;

  const _NotificationTile({required this.item});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final timeStr = DateFormat('MMM d, h:mm a').format(item.createdAt.toLocal());
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    Color iconBg;
    Color iconFg;
    IconData icon;

    switch (item.type) {
      case 'chat':
        iconBg = CampusColors.amber.withValues(alpha: 0.15);
        iconFg = CampusColors.amber;
        icon = Icons.chat_bubble_rounded;
        break;
      case 'offer':
        iconBg = CampusColors.warning.withValues(alpha: 0.15);
        iconFg = CampusColors.warning;
        icon = Icons.local_offer_rounded;
        break;
      case 'verification':
        iconBg = CampusColors.success.withValues(alpha: 0.15);
        iconFg = CampusColors.success;
        icon = Icons.verified_user_rounded;
        break;
      case 'listing_bump':
        iconBg = const Color(0xFF8B5CF6).withValues(alpha: 0.15);
        iconFg = const Color(0xFF8B5CF6);
        icon = Icons.bolt_rounded;
        break;
      default:
        iconBg = CampusColors.info.withValues(alpha: 0.15);
        iconFg = CampusColors.info;
        icon = Icons.campaign_rounded;
    }

    return Dismissible(
      key: Key(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: CampusColors.error,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: CampusSpacing.xl),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      onDismissed: (_) {
        ref.read(notificationRepositoryProvider).deleteNotification(item.id);
      },
      child: ListTile(
        tileColor: item.isRead
            ? Colors.transparent
            : (isDark
                ? CampusColors.amber.withValues(alpha: 0.08)
                : CampusColors.surfaceHighlight),
        onTap: () {
          HapticFeedback.lightImpact();
          if (!item.isRead) {
            ref.read(notificationRepositoryProvider).markAsRead(item.id);
          }
          _handleNavigation(context, item);
        },
        leading: Stack(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: iconBg,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconFg, size: 22),
            ),
            if (!item.isRead)
              Positioned(
                top: 0,
                right: 0,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: CampusColors.amber,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isDark ? CampusColors.backgroundDark : CampusColors.background,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
          ],
        ),
        title: Text(
          item.title,
          style: CampusTextStyles.headingSM(color: textPrimary),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 3),
            Text(
              item.body,
              style: CampusTextStyles.bodySM(color: textSecondary),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              timeStr,
              style: CampusTextStyles.meta(color: textSecondary),
            ),
          ],
        ),
        isThreeLine: true,
      ),
    );
  }

  void _handleNavigation(BuildContext context, NotificationItem item) {
    final data = item.data;
    final chatId = data['chat_id'] as String?;
    final listingId = data['listing_id'] as String?;
    final listingType = data['listing_type'] as String?;

    if (chatId != null && chatId.isNotEmpty) {
      context.push('/chat/$chatId');
      return;
    }

    if (item.type == 'verification') {
      context.push('/verification');
      return;
    }

    if (listingId != null && listingId.isNotEmpty) {
      if (listingType == 'marketplace') {
        context.push('/marketplace/$listingId');
      } else {
        context.push('/listing/$listingId');
      }
      return;
    }
  }
}
