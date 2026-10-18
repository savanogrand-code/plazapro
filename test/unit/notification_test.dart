import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/core/services/push_notification_service.dart';
import 'package:plaza/features/notifications/models/notification_item.dart';
import 'package:plaza/features/notifications/repositories/notification_repository.dart';

void main() {
  group('Notification Models and Services Tests', () {
    test('NotificationItem JSON serialization and deserialization roundtrip', () {
      final now = DateTime.now();
      final item = NotificationItem(
        id: 'notif_1001',
        userId: 'usr_student_fulafia_01',
        title: 'New Offer Received',
        body: 'A student made an offer of ₦15,000 on your textbook.',
        type: 'offer',
        data: {
          'chat_id': 'conv_999',
          'offer_id': 'ofr_456',
        },
        isRead: false,
        createdAt: now,
      );

      final json = item.toJson();
      expect(json['id'], 'notif_1001');
      expect(json['user_id'], 'usr_student_fulafia_01');
      expect(json['title'], 'New Offer Received');
      expect(json['body'], 'A student made an offer of ₦15,000 on your textbook.');
      expect(json['type'], 'offer');
      expect(json['is_read'], false);
      expect(json['data']['chat_id'], 'conv_999');

      final deserialized = NotificationItem.fromJson(json);
      expect(deserialized.id, item.id);
      expect(deserialized.userId, item.userId);
      expect(deserialized.title, item.title);
      expect(deserialized.body, item.body);
      expect(deserialized.type, item.type);
      expect(deserialized.isRead, item.isRead);
      expect(deserialized.data['offer_id'], 'ofr_456');
    });

    test('NotificationItem resilient deserialization with missing fields', () {
      final partialJson = {
        'id': 'notif_minimal',
        'user_id': 'usr_minimal',
      };

      final item = NotificationItem.fromJson(partialJson);
      expect(item.id, 'notif_minimal');
      expect(item.userId, 'usr_minimal');
      expect(item.title, 'Notification');
      expect(item.body, '');
      expect(item.type, 'general');
      expect(item.isRead, false);
      expect(item.data, isEmpty);
      expect(item.createdAt, isA<DateTime>());
    });

    test('NotificationItem copyWith updates fields correctly', () {
      final item = NotificationItem(
        id: 'notif_orig',
        userId: 'usr_orig',
        title: 'Original Title',
        body: 'Original Body',
        type: 'chat',
        isRead: false,
        createdAt: DateTime.now(),
      );

      final updated = item.copyWith(
        title: 'Updated Title',
        isRead: true,
      );

      expect(updated.id, 'notif_orig');
      expect(updated.title, 'Updated Title');
      expect(updated.body, 'Original Body');
      expect(updated.isRead, true);
    });

    test('NotificationRepository graceful null-client fallback', () async {
      final repo = NotificationRepository(null);

      // Stream fallback
      final streamList = await repo.streamNotifications('usr_123').first;
      expect(streamList, isEmpty);

      // Future fetch fallback
      final list = await repo.getNotifications('usr_123');
      expect(list, isEmpty);

      // Unread count fallback
      final unreadCount = await repo.getUnreadCount('usr_123');
      expect(unreadCount, 0);

      // Mark as read should complete without throwing
      expect(repo.markAsRead('notif_123'), completes);
      expect(repo.markAllAsRead('usr_123'), completes);
    });

    test('PushNotificationService graceful simulation fallback when uninitialized', () async {
      final service = PushNotificationService(null);

      // Single notification simulation
      final sendResult = await service.sendNotificationToUser(
        recipientId: 'usr_recipient_01',
        title: 'Campus Chat',
        body: 'Is this hostel space still available?',
        type: 'chat',
        data: {'chat_id': 'c_1'},
      );

      expect(sendResult.isSuccess, isTrue);
      expect(sendResult.fcmSimulated, isTrue);
      expect(sendResult.fcmSent, isFalse);
      expect(sendResult.message, contains('simulated'));

      // Broadcast notification simulation
      final broadcastResult = await service.sendBroadcastNotification(
        title: 'FULAFIA Semester Orientation',
        body: 'All students are invited to the main auditorium tomorrow at 10 AM.',
        segment: 'all',
      );

      expect(broadcastResult.isSuccess, isTrue);
      expect(broadcastResult.fcmSimulated, isTrue);
      expect(broadcastResult.message, contains('simulated'));
    });
  });
}
