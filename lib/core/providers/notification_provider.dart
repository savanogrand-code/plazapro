import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/providers/auth_provider.dart';
import '../router/app_router.dart';
import '../../app.dart';

class InAppNotificationService {
  final Ref ref;
  RealtimeChannel? _messagesChannel;
  RealtimeChannel? _notificationsChannel;
  final Set<String> _userConversationIds = {};
  DateTime _lastConversationsFetch = DateTime.fromMillisecondsSinceEpoch(0);

  InAppNotificationService(this.ref) {
    _init();
    ref.listen<AsyncValue<User?>>(authUserProvider, (prev, next) {
      final prevUser = prev?.value;
      final nextUser = next.value;
      if (prevUser?.id != nextUser?.id) {
        dispose();
        _userConversationIds.clear();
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
      await _refreshUserConversations(user.id);

      // 1. Listen for user-scoped notifications (orders, offers, announcements, verifications)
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

      // 2. Listen for messages with strict participant verification
      _messagesChannel = Supabase.instance.client
          .channel('user-chat-messages:${user.id}')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'messages',
            callback: (payload) async {
              final message = payload.newRecord;
              if (message['sender_id'] == user.id) return;

              final conversationId = message['conversation_id'] as String?;
              if (conversationId == null) return;

              // Ensure current user is genuinely a participant of this conversation
              final isParticipant = await _verifyParticipant(conversationId, user.id);
              if (isParticipant) {
                _showMessageNotification(message);
              }
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint('InAppNotificationService init error: $e');
    }
  }

  Future<void> _refreshUserConversations(String userId) async {
    try {
      final res = await Supabase.instance.client
          .from('conversations')
          .select('id')
          .or('participant_1.eq.$userId,participant_2.eq.$userId');

      final list = (res as List).map((e) => e['id']?.toString()).whereType<String>();
      _userConversationIds.addAll(list);
      _lastConversationsFetch = DateTime.now();
    } catch (_) {}
  }

  Future<bool> _verifyParticipant(String conversationId, String userId) async {
    if (_userConversationIds.contains(conversationId)) return true;

    // Refresh if cache is older than 30 seconds or item not found
    if (DateTime.now().difference(_lastConversationsFetch).inSeconds > 30) {
      await _refreshUserConversations(userId);
      if (_userConversationIds.contains(conversationId)) return true;
    }

    try {
      final check = await Supabase.instance.client
          .from('conversations')
          .select('id')
          .eq('id', conversationId)
          .or('participant_1.eq.$userId,participant_2.eq.$userId')
          .maybeSingle();

      if (check != null) {
        _userConversationIds.add(conversationId);
        return true;
      }
    } catch (_) {}

    return false;
  }

  void _showMessageNotification(Map<String, dynamic> message) {
    final context = rootNavigatorKey.currentContext;
    if (context == null) return;

    // Don't show if we are already on the chat screen for this conversation
    final currentLocation = GoRouterState.of(context).uri.toString();
    final conversationId = message['conversation_id']?.toString() ?? '';
    if (currentLocation.contains('/chat/$conversationId')) {
      return;
    }

    String preview = message['content']?.toString() ?? 'New message';
    if (preview.startsWith('[AUDIO:')) {
      preview = '🎙️ Sent a voice note';
    } else if (preview.startsWith('[MEDIA:')) {
      preview = '📷 Sent a photo';
    } else if (preview.startsWith('[OFFER:')) {
      preview = '💰 Sent a deal offer';
    } else if (preview.startsWith('[MEETUP:')) {
      preview = '📍 Proposed a safe meetup';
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
                    preview,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () {
                scaffoldMessengerKey.currentState?.hideCurrentSnackBar();
                context.push('/chat/$conversationId');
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
    _messagesChannel?.unsubscribe();
    _messagesChannel = null;
    _notificationsChannel?.unsubscribe();
    _notificationsChannel = null;
  }
}

final notificationServiceProvider = Provider<InAppNotificationService>((ref) {
  final service = InAppNotificationService(ref);
  ref.onDispose(() => service.dispose());
  return service;
});
