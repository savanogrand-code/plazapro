import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/plaza_empty_state.dart';
import '../../../shared/widgets/plaza_skeleton.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/notification_item.dart';
import '../providers/notification_provider.dart';
import '../repositories/notification_repository.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final notificationsAsync = ref.watch(userNotificationsStreamProvider);
    final filter = ref.watch(notificationFilterProvider);
    final currentUserId = ref.watch(authUserProvider).value?.id;

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        title: const Text(
          'Notifications',
          style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: -0.3),
        ),
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: context.canPop()
            ? IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                onPressed: () => context.pop(),
              )
            : null,
        actions: [
          TextButton.icon(
            onPressed: currentUserId == null
                ? null
                : () {
                    HapticFeedback.lightImpact();
                    ref.read(notificationRepositoryProvider).markAllAsRead(currentUserId);
                  },
            icon: const Icon(Icons.done_all_rounded, size: 18),
            label: const Text('Mark all read', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                _buildFilterChip(context, ref, 'All', 'all', filter),
                const SizedBox(width: 8),
                _buildFilterChip(context, ref, 'Messages', 'chat', filter),
                const SizedBox(width: 8),
                _buildFilterChip(context, ref, 'Offers', 'offer', filter),
                const SizedBox(width: 8),
                _buildFilterChip(context, ref, 'Campus & System', 'system', filter),
              ],
            ),
          ),
          const Divider(height: 1),

          // Notifications List
          Expanded(
            child: RefreshIndicator(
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
                        child: PlazaEmptyState(
                          icon: Icons.notifications_none_rounded,
                          title: 'No Notifications Yet',
                          subtitle: 'You\'ll receive real-time campus trade alerts, chat messages, and offer updates here.',
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: filtered.length,
                    separatorBuilder: (context, index) => Divider(
                      height: 1,
                      color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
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
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  itemCount: 6,
                  itemBuilder: (_, _) => const PlazaNotificationSkeletonRow(),
                ),
                error: (err, _) => Center(
                  child: Text('Error loading notifications: $err', style: const TextStyle(color: Colors.red)),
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
  ) {
    final plaza = context.plaza;
    final isSelected = activeFilter == filterValue;

    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) {
        HapticFeedback.selectionClick();
        ref.read(notificationFilterProvider.notifier).state = filterValue;
      },
      selectedColor: plaza.accent,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : plaza.textSecondary,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
        fontSize: 13,
      ),
      backgroundColor: plaza.surfaceAltColor,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
  }
}

class _NotificationTile extends ConsumerWidget {
  final NotificationItem item;

  const _NotificationTile({required this.item});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final timeStr = DateFormat('MMM d, h:mm a').format(item.createdAt.toLocal());

    Color iconBg;
    Color iconFg;
    IconData icon;

    switch (item.type) {
      case 'chat':
        iconBg = plaza.accent.withValues(alpha: 0.15);
        iconFg = plaza.accent;
        icon = Icons.chat_bubble_rounded;
        break;
      case 'offer':
        iconBg = AppColors.warning.withValues(alpha: 0.15);
        iconFg = AppColors.warning;
        icon = Icons.local_offer_rounded;
        break;
      case 'verification':
        iconBg = AppColors.success.withValues(alpha: 0.15);
        iconFg = AppColors.success;
        icon = Icons.verified_user_rounded;
        break;
      case 'listing_bump':
        iconBg = Colors.purple.withValues(alpha: 0.15);
        iconFg = Colors.purple;
        icon = Icons.bolt_rounded;
        break;
      default:
        iconBg = Colors.blue.withValues(alpha: 0.15);
        iconFg = Colors.blue;
        icon = Icons.campaign_rounded;
    }

    return Dismissible(
      key: Key(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Colors.red.shade700,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      onDismissed: (_) {
        ref.read(notificationRepositoryProvider).deleteNotification(item.id);
      },
      child: ListTile(
        tileColor: item.isRead
            ? Colors.transparent
            : (isDark ? plaza.accent.withValues(alpha: 0.08) : plaza.accent.withValues(alpha: 0.05)),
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
                    color: plaza.accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: plaza.bg, width: 1.5),
                  ),
                ),
              ),
          ],
        ),
        title: Text(
          item.title,
          style: TextStyle(
            fontWeight: item.isRead ? FontWeight.w600 : FontWeight.w800,
            fontSize: 14,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 3),
            Text(
              item.body,
              style: TextStyle(
                color: item.isRead ? plaza.textSecondary : (isDark ? Colors.white70 : Colors.black87),
                fontSize: 13,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              timeStr,
              style: TextStyle(color: plaza.textSecondary, fontSize: 11),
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
