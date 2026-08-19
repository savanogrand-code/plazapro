import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/theme/app_theme.dart';
import '../models/app_notification.dart';
import '../providers/notifications_provider.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  String _selectedFilter = 'All';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final notifications = ref.watch(notificationsProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);

    final filtered = notifications.where((n) {
      if (_selectedFilter == 'Unread') return !n.isRead;
      if (_selectedFilter == 'Deals') return n.type == NotificationType.offer;
      if (_selectedFilter == 'Messages') return n.type == NotificationType.message;
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        title: Row(
          children: [
            const Text(
              'Activity & Notifications',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
            ),
            if (unreadCount > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: plaza.accent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$unreadCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (notifications.isNotEmpty)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (val) {
                if (val == 'read_all') {
                  HapticFeedback.lightImpact();
                  ref.read(notificationsProvider.notifier).markAllAsRead();
                } else if (val == 'clear_all') {
                  HapticFeedback.lightImpact();
                  ref.read(notificationsProvider.notifier).clearAll();
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'read_all',
                  child: Row(
                    children: [
                      Icon(Icons.done_all_rounded, size: 18),
                      SizedBox(width: 10),
                      Text('Mark all as read'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'clear_all',
                  child: Row(
                    children: [
                      Icon(Icons.clear_all_rounded, size: 18, color: Colors.red),
                      SizedBox(width: 10),
                      Text('Clear all notifications', style: TextStyle(color: Colors.red)),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
      body: Column(
        children: [
          // Filter Chips
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              children: [
                _buildFilterChip('All', isDark),
                _buildFilterChip('Unread', isDark),
                _buildFilterChip('Deals', isDark),
                _buildFilterChip('Messages', isDark),
              ],
            ),
          ),
          const Divider(height: 1),

          // Notifications List
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.notifications_off_outlined,
                          size: 56,
                          color: plaza.textSecondary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No notifications in this filter',
                          style: TextStyle(
                            color: plaza.textSecondary,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'We\'ll notify you about chats, offers, and campus updates.',
                          style: TextStyle(
                            color: plaza.textSecondary.withValues(alpha: 0.8),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final notif = filtered[index];
                      final iconData = _getIconForType(notif.type);
                      final iconColor = _getColorForType(notif.type, plaza);

                      return Dismissible(
                        key: ValueKey(notif.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          decoration: BoxDecoration(
                            color: Colors.red.shade400,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(Icons.delete_outline_rounded,
                              color: Colors.white, size: 28),
                        ),
                        onDismissed: (_) {
                          ref
                              .read(notificationsProvider.notifier)
                              .removeNotification(notif.id);
                        },
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: notif.isRead
                                ? (isDark
                                    ? Colors.white.withValues(alpha: 0.03)
                                    : Colors.white)
                                : (isDark
                                    ? plaza.accent.withValues(alpha: 0.12)
                                    : plaza.accent.withValues(alpha: 0.06)),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: notif.isRead
                                  ? (isDark
                                      ? Colors.white10
                                      : Colors.black.withValues(alpha: 0.06))
                                  : plaza.accent.withValues(alpha: 0.3),
                            ),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            leading: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: iconColor.withValues(alpha: 0.15),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(iconData, color: iconColor, size: 22),
                            ),
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    notif.title,
                                    style: TextStyle(
                                      fontWeight: notif.isRead
                                          ? FontWeight.w700
                                          : FontWeight.w900,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                                Text(
                                  _formatTime(notif.timestamp),
                                  style: TextStyle(
                                    color: plaza.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                notif.message,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: notif.isRead
                                      ? plaza.textSecondary
                                      : null,
                                  height: 1.3,
                                ),
                              ),
                            ),
                            onTap: () {
                              ref
                                  .read(notificationsProvider.notifier)
                                  .markAsRead(notif.id);
                              if (notif.route != null && context.mounted) {
                                context.push(notif.route!);
                              }
                            },
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, bool isDark) {
    final isSelected = _selectedFilter == label;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (_) {
          HapticFeedback.selectionClick();
          setState(() => _selectedFilter = label);
        },
        selectedColor: isDark ? Colors.white : Colors.black,
        labelStyle: TextStyle(
          color: isSelected
              ? (isDark ? Colors.black : Colors.white)
              : (isDark ? Colors.white70 : Colors.black87),
          fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
          fontSize: 13,
        ),
        checkmarkColor: isDark ? Colors.black : Colors.white,
        backgroundColor:
            isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.04),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: isSelected
                ? Colors.transparent
                : (isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.08)),
          ),
        ),
      ),
    );
  }

  IconData _getIconForType(NotificationType type) {
    switch (type) {
      case NotificationType.message:
        return Icons.chat_bubble_outline_rounded;
      case NotificationType.offer:
        return Icons.local_offer_outlined;
      case NotificationType.verification:
        return Icons.verified_user_outlined;
      case NotificationType.system:
        return Icons.campaign_outlined;
    }
  }

  Color _getColorForType(NotificationType type, dynamic plaza) {
    switch (type) {
      case NotificationType.message:
        return Colors.blue;
      case NotificationType.offer:
        return Colors.orange;
      case NotificationType.verification:
        return Colors.green;
      case NotificationType.system:
        return Colors.purple;
    }
  }

  String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat.MMMd().format(dt);
  }
}
