import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/providers/auth_provider.dart';
import '../router/app_router.dart';
import '../../app.dart';

class InAppNotificationService {
  final Ref ref;
  RealtimeChannel? _channel;

  InAppNotificationService(this.ref) {
    _init();
  }

  void _init() {
    final user = ref.read(authUserProvider).value;
    if (user == null) return;

    try {
      _channel = Supabase.instance.client
          .channel('public:messages')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'messages',
            callback: (payload) {
              final message = payload.newRecord;
              if (message['sender_id'] != user.id) {
                _showNotification(message);
              }
            },
          )
          .subscribe();
    } catch (_) {}
  }

  void _showNotification(Map<String, dynamic> message) {
    final context = rootNavigatorKey.currentContext;
    if (context == null) return;

    // Don't show if we are already on the chat screen for this conversation
    final currentLocation = GoRouterState.of(context).uri.toString();
    if (currentLocation.contains('/chat/${message['conversation_id']}')) {
      return;
    }

    scaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.chat_bubble_rounded, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('New Message', style: TextStyle(fontWeight: FontWeight.bold)),
                  Text(
                    message['content'] as String,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () {
                scaffoldMessengerKey.currentState?.hideCurrentSnackBar();
                context.push('/chat/${message['conversation_id']}');
              },
              child: const Text('REPLY', style: TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold)),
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
    _channel?.unsubscribe();
  }
}

final notificationServiceProvider = Provider<InAppNotificationService>((ref) {
  final service = InAppNotificationService(ref);
  ref.onDispose(() => service.dispose());
  return service;
});
