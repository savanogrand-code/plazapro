import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/notification_item.dart';
import '../repositories/notification_repository.dart';

final notificationFilterProvider = StateProvider<String>((ref) => 'all');

final userNotificationsStreamProvider = StreamProvider<List<NotificationItem>>((ref) {
  final user = ref.watch(authUserProvider).value;
  if (user == null) return Stream.value([]);

  final repo = ref.watch(notificationRepositoryProvider);
  return repo.streamNotifications(user.id);
});

final unreadNotificationCountProvider = Provider<int>((ref) {
  final notifications = ref.watch(userNotificationsStreamProvider).value ?? [];
  return notifications.where((n) => !n.isRead).length;
});
