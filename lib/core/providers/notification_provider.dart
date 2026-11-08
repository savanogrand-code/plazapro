import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/auth/providers/auth_provider.dart';
import '../router/app_router.dart';
import '../../app.dart';

class InAppNotificationService {
  final Ref ref;
  RealtimeChannel? _notificationsChannel;

  InAppNotificationService(this.ref) {
    _init();
    ref.listen<AsyncValue<User?>>(authUserProvider, (prev, next) {
      final prevUser = prev?.value;
      final nextUser = next.value;
      if (prevUser?.id != nextUser?.id) {
        dispose();
        _init();
      }
    });
  }

  void _init() async {
    final user = ref.read(authUserProvider).value;
    if (user == null) {
      dispose();
      return;
    }

    try {
      // FIX F3: Listen strictly for user-scoped notifications (orders, offers, announcements, verifications)
      // Chat notifications and announcements are routed via user_id scoped notifications table.
      // Global broadcast on messages table is completely removed to prevent campus-wide eavesdropping.
      _notificationsChannel = Supabase.instance.client
          .channel('user-notifications:${user.id}')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'notifications',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: user.id,
            ),
            callback: (payload) {
              final record = payload.newRecord;
              _showNotificationItem(record);
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint('InAppNotificationService init error: $e');
    }
  }

  void _showNotificationItem(Map<String, dynamic> notif) {
    final context = rootNavigatorKey.currentContext;
    if (context == null) return;

    final title = notif['title']?.toString() ?? 'Plaza Notification';
    final body = notif['body']?.toString() ?? '';

    scaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.notifications_active_rounded, color: Colors.amber),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
                  if (body.isNotEmpty)
                    Text(
                      body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                ],
              ),
            ),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void dispose() {
    _notificationsChannel?.unsubscribe();
    _notificationsChannel = null;
  }
}

final notificationServiceProvider = Provider<InAppNotificationService>((ref) {
  final service = InAppNotificationService(ref);
  ref.onDispose(() => service.dispose());
  return service;
});
