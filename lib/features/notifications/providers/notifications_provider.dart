import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/app_notification.dart';

class NotificationsNotifier extends StateNotifier<List<AppNotification>> {
  final SupabaseClient _client;
  RealtimeChannel? _msgChannel;
  RealtimeChannel? _offerChannel;

  NotificationsNotifier(this._client) : super([]) {
    _initSampleData();
    _listenRealtime();
  }

  void _initSampleData() {
    final now = DateTime.now();
    state = [
      AppNotification(
        id: '1',
        title: 'Welcome to Plaza Campus!',
        message: 'Explore verified student hostels and second-hand gear from course mates.',
        type: NotificationType.system,
        timestamp: now.subtract(const Duration(hours: 2)),
        isRead: false,
        route: '/home',
      ),
      AppNotification(
        id: '2',
        title: 'Campus Safety Tip',
        message: 'Always inspect hostel properties in person before making full payments.',
        type: NotificationType.system,
        timestamp: now.subtract(const Duration(days: 1)),
        isRead: true,
        route: '/housing',
      ),
    ];
  }

  void _listenRealtime() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;

    // Listen to new messages
    _msgChannel = _client
        .channel('notif:messages')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          callback: (payload) {
            final msg = payload.newRecord;
            if (msg['sender_id'] != userId) {
              final newNotif = AppNotification(
                id: msg['id'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
                title: 'New Message',
                message: msg['content'] ?? 'You received a new message',
                type: NotificationType.message,
                timestamp: DateTime.now(),
                isRead: false,
                route: '/chat/${msg['conversation_id']}',
                data: msg,
              );
              state = [newNotif, ...state];
            }
          },
        )
        .subscribe();

    // Listen to offer changes
    _offerChannel = _client
        .channel('notif:offers')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'offers',
          callback: (payload) {
            final offer = payload.newRecord;
            if (offer.isNotEmpty) {
              final isBuyer = offer['buyer_id'] == userId;
              final isSeller = offer['seller_id'] == userId;
              if (isBuyer || isSeller) {
                final status = offer['status'] as String? ?? 'pending';
                String title = 'Deal Update';
                String msgText = 'An offer for ₦${offer['amount']} has been updated.';
                if (status == 'accepted') {
                  title = '🎉 Offer Accepted!';
                  msgText = 'Your offer of ₦${offer['amount']} was accepted! Proceed with handover.';
                } else if (status == 'countered') {
                  title = '🏷️ Counter-Offer Proposed';
                  msgText = 'A counter offer of ₦${offer['counter_amount'] ?? offer['amount']} was made.';
                } else if (status == 'completed') {
                  title = '✅ Deal Completed';
                  msgText = 'Handover complete! Remember to leave a rating and review.';
                }

                final newNotif = AppNotification(
                  id: offer['id'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
                  title: title,
                  message: msgText,
                  type: NotificationType.offer,
                  timestamp: DateTime.now(),
                  isRead: false,
                  route: '/chat/${offer['conversation_id']}',
                  data: offer,
                );
                state = [newNotif, ...state.where((n) => n.id != offer['id'])];
              }
            }
          },
        )
        .subscribe();
  }

  void markAsRead(String id) {
    state = [
      for (final notif in state)
        if (notif.id == id) notif.copyWith(isRead: true) else notif
    ];
  }

  void markAllAsRead() {
    state = [for (final notif in state) notif.copyWith(isRead: true)];
  }

  void clearAll() {
    state = [];
  }

  void removeNotification(String id) {
    state = state.where((n) => n.id != id).toList();
  }

  @override
  void dispose() {
    _msgChannel?.unsubscribe();
    _offerChannel?.unsubscribe();
    super.dispose();
  }
}

final notificationsProvider =
    StateNotifierProvider<NotificationsNotifier, List<AppNotification>>((ref) {
  return NotificationsNotifier(Supabase.instance.client);
});

final unreadNotificationsCountProvider = Provider<int>((ref) {
  final notifs = ref.watch(notificationsProvider);
  return notifs.where((n) => !n.isRead).length;
});
