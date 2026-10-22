import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/notification_item.dart';

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  try {
    return NotificationRepository(Supabase.instance.client);
  } catch (_) {
    return NotificationRepository(null);
  }
});

class NotificationRepository {
  final SupabaseClient? _client;

  NotificationRepository([this._client]);

  Stream<List<NotificationItem>> streamNotifications(String userId) {
    if (_client == null) return Stream.value([]);

    try {
      return _client
          .from('notifications')
          .stream(primaryKey: ['id'])
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .map((list) => list.map((json) => NotificationItem.fromJson(json)).toList())
          .handleError((error) {
            debugPrint('Error streaming notifications: $error');
            return <NotificationItem>[];
          });
    } catch (e) {
      debugPrint('Error streaming notifications: $e');
      return Stream.value([]);
    }
  }

  Future<List<NotificationItem>> getNotifications(String userId, {int limit = 50}) async {
    if (_client == null) return [];

    try {
      final res = await _client
          .from('notifications')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .limit(limit);

      return (res as List).map((json) => NotificationItem.fromJson(json)).toList();
    } catch (e) {
      debugPrint('Error fetching notifications: $e');
      return [];
    }
  }

  Future<int> getUnreadCount(String userId) async {
    if (_client == null) return 0;

    try {
      final res = await _client
          .from('notifications')
          .count(CountOption.exact)
          .eq('user_id', userId)
          .eq('is_read', false);

      return res;
    } catch (_) {
      try {
        final res = await _client
            .from('notifications')
            .select('id')
            .eq('user_id', userId)
            .eq('is_read', false);
        return res.length;
      } catch (_) {
        return 0;
      }
    }
  }

  Future<void> markAsRead(String notificationId) async {
    if (_client == null) return;
    try {
      await _client
          .from('notifications')
          .update({'is_read': true})
          .eq('id', notificationId);
    } catch (e) {
      debugPrint('Error marking notification as read: $e');
    }
  }

  Future<void> markAllAsRead(String userId) async {
    if (_client == null) return;
    try {
      await _client
          .from('notifications')
          .update({'is_read': true})
          .eq('user_id', userId)
          .eq('is_read', false);
    } catch (e) {
      debugPrint('Error marking all notifications as read: $e');
    }
  }

  Future<void> deleteNotification(String notificationId) async {
    if (_client == null) return;
    try {
      await _client.from('notifications').delete().eq('id', notificationId);
    } catch (e) {
      debugPrint('Error deleting notification: $e');
    }
  }
}
