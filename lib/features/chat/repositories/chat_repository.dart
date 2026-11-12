import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/cloudinary_service.dart';
import '../../../core/services/push_notification_service.dart';
import '../models/chat_model.dart';

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository(
    Supabase.instance.client,
    ref.watch(pushNotificationServiceProvider),
  );
});

class ChatRepository {
  final SupabaseClient _client;
  final PushNotificationService? _pushService;

  ChatRepository(this._client, [this._pushService]);

  Future<Conversation> getOrCreateConversation({
    required String listingId,
    required String listingType,
    required String currentUserId,
    required String ownerId,
  }) async {
    // 1. Try finding conversation with this exact listing first
    if (listingId.isNotEmpty) {
      final exactMatch = await _client
          .from('conversations')
          .select()
          .eq('listing_id', listingId)
          .or('and(participant_1.eq.$currentUserId,participant_2.eq.$ownerId),and(participant_1.eq.$ownerId,participant_2.eq.$currentUserId)')
          .maybeSingle();

      if (exactMatch != null) {
        return Conversation.fromJson(exactMatch);
      }
    }

    // 2. Look for any existing conversation between these two users
    final response = await _client
        .from('conversations')
        .select()
        .or('and(participant_1.eq.$currentUserId,participant_2.eq.$ownerId),and(participant_1.eq.$ownerId,participant_2.eq.$currentUserId)')
        .order('last_message_at', ascending: false)
        .limit(1)
        .maybeSingle();

    if (response != null) {
      final conv = Conversation.fromJson(response);
      // Try updating pinned listing context gracefully
      if (listingId.isNotEmpty && (conv.listingId != listingId || conv.listingType != listingType)) {
        try {
          await _client.from('conversations').update({
            'listing_id': listingId,
            'listing_type': listingType,
            'last_message_at': DateTime.now().toUtc().toIso8601String(),
          }).eq('id', conv.id);
          return conv.copyWith(listingId: listingId, listingType: listingType);
        } catch (_) {
          // If unique constraint on legacy schema prevents updating listing_id, still proceed smoothly
          return conv;
        }
      }
      return conv;
    }

    // 3. Create new conversation between the 2 users
    final p1 = currentUserId.compareTo(ownerId) < 0 ? currentUserId : ownerId;
    final p2 = currentUserId.compareTo(ownerId) < 0 ? ownerId : currentUserId;

    try {
      final newConv = await _client
          .from('conversations')
          .insert({
            'listing_id': listingId,
            'listing_type': listingType,
            'participant_1': p1,
            'participant_2': p2,
          })
          .select()
          .single();

      return Conversation.fromJson(newConv);
    } catch (_) {
      final fallback = await _client
          .from('conversations')
          .select()
          .or('and(participant_1.eq.$currentUserId,participant_2.eq.$ownerId),and(participant_1.eq.$ownerId,participant_2.eq.$currentUserId)')
          .limit(1)
          .single();
      return Conversation.fromJson(fallback);
    }
  }

  Stream<List<Conversation>> streamUserConversations(String userId) {
    return _client
        .from('conversations')
        .stream(primaryKey: ['id'])
        .map((list) {
      final conversations = list
          .where((c) => c['participant_1'] == userId || c['participant_2'] == userId)
          .map((json) => Conversation.fromJson(json))
          .toList();
      
      conversations.sort((a, b) {
        final aTime = a.lastMessageAt ?? a.createdAt;
        final bTime = b.lastMessageAt ?? b.createdAt;
        return bTime.compareTo(aTime);
      });
      
      return conversations;
    });
  }

  Stream<List<ChatMessage>> streamMessages(String conversationId) {
    return _client
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('conversation_id', conversationId)
        .order('created_at')
        .map((list) => list.map((json) => ChatMessage.fromJson(json)).toList());
  }

  Future<void> sendMessage(
    String conversationId,
    String senderId,
    String content, {
    String? mediaUrl,
    String? mediaType,
  }) async {
    final payload = <String, dynamic>{
      'conversation_id': conversationId,
      'sender_id': senderId,
      'content': content,
      if (mediaUrl != null) 'media_url': mediaUrl,
      if (mediaType != null) 'media_type': mediaType,
    };

    await _client.from('messages').insert(payload);

    final nowIso = DateTime.now().toUtc().toIso8601String();
    await _client
        .from('conversations')
        .update({
          'last_message_at': nowIso,
          'last_message_text': content,
          'last_message_sender_id': senderId,
        })
        .eq('id', conversationId);

    // Dispatch push notification to recipient asynchronously
    if (_pushService != null) {
      try {
        final conv = await _client
            .from('conversations')
            .select('participant_1, participant_2')
            .eq('id', conversationId)
            .maybeSingle();

        if (conv != null) {
          final p1 = conv['participant_1'] as String?;
          final p2 = conv['participant_2'] as String?;
          final recipientId = p1 == senderId ? p2 : p1;

          if (recipientId != null && recipientId.isNotEmpty) {
            String preview = content;
            if (content.startsWith('[AUDIO:')) {
              preview = '🎙️ Sent a voice note';
            } else if (content.startsWith('[MEDIA:')) {
              preview = '📷 Sent a photo';
            } else if (content.startsWith('[OFFER:')) {
              preview = '💰 Sent an offer';
            } else if (content.startsWith('[MEETUP:')) {
              preview = '📍 Proposed a meetup';
            } else if (content.startsWith('[SAFETY_FLAG] ')) {
              preview = content.replaceFirst('[SAFETY_FLAG] ', '');
            }

            final senderRes = await _client
                .from('profiles')
                .select('full_name')
                .eq('id', senderId)
                .maybeSingle();
            final senderName = senderRes?['full_name'] as String? ?? 'Campus Message';

            _pushService.sendNotificationToUser(
              recipientId: recipientId,
              title: senderName,
              body: preview,
              type: 'chat',
              data: {
                'chat_id': conversationId,
                'sender_id': senderId,
              },
            );
          }
        }
      } catch (e) {
        debugPrint('Error dispatching message push: $e');
      }
    }
  }

  Future<void> markMessagesAsRead(String conversationId, String currentUserId) async {
    await _client
        .from('messages')
        .update({'is_read': true})
        .eq('conversation_id', conversationId)
        .neq('sender_id', currentUserId)
        .eq('is_read', false);
  }

  Stream<int> streamUnreadCount(String userId) async* {
    yield await getUnreadCount(userId);

    await for (final _ in streamUserConversations(userId)) {
      yield await getUnreadCount(userId);
    }
  }

  Future<List<Conversation>> getUserConversations(String userId) async {
    final response = await _client
        .from('conversations')
        .select()
        .or('participant_1.eq.$userId,participant_2.eq.$userId')
        .order('last_message_at', ascending: false);
    return (response as List).map((json) => Conversation.fromJson(json)).toList();
  }

  Future<int> getUnreadCount(String userId) async {
    try {
      final convs = await _client
          .from('conversations')
          .select('id')
          .or('participant_1.eq.$userId,participant_2.eq.$userId');
      final convList = convs as List;
      if (convList.isEmpty) return 0;
      final convIds = convList.map((c) => c['id']).toList();

      final res = await _client
          .from('messages')
          .count(CountOption.exact)
          .eq('is_read', false)
          .neq('sender_id', userId)
          .filter('conversation_id', 'in', convIds);
      return res;
    } catch (_) {
      try {
        final convs = await _client
            .from('conversations')
            .select('id')
            .or('participant_1.eq.$userId,participant_2.eq.$userId');
        final convList = convs as List;
        if (convList.isEmpty) return 0;
        final convIds = convList.map((c) => c['id']).toList();

        final res = await _client
            .from('messages')
            .select('id')
            .eq('is_read', false)
            .neq('sender_id', userId)
            .filter('conversation_id', 'in', convIds);
        return (res as List).length;
      } catch (_) {
        return 0;
      }
    }
  }

  Future<ChatMessage?> getLastMessage(String conversationId) async {
    try {
      final res = await _client
          .from('messages')
          .select()
          .eq('conversation_id', conversationId)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();
      if (res == null) return null;
      return ChatMessage.fromJson(res);
    } catch (_) {
      return null;
    }
  }

  Future<String> uploadChatMedia(String conversationId, XFile file) async {
    // 1. Try Cloudinary first
    try {
      final cloudUrl = await CloudinaryService.uploadImage(file);
      if (cloudUrl != null && cloudUrl.isNotEmpty) {
        return cloudUrl;
      }
    } catch (_) {}

    // 2. Fallback to Supabase Storage
    try {
      final extension = p.extension(file.name);
      final fileName = '$conversationId/${DateTime.now().millisecondsSinceEpoch}$extension';
      final bytes = await file.readAsBytes();

      await _client.storage.from('marketplace-photos').uploadBinary(
            fileName,
            bytes,
            fileOptions: const FileOptions(cacheControl: '3600', upsert: true),
          );

      return _client.storage.from('marketplace-photos').getPublicUrl(fileName);
    } catch (e) {
      debugPrint('Chat media upload fallback error: $e');
      rethrow;
    }
  }

  Future<void> deleteConversation(String conversationId) async {
    try {
      await _client.from('messages').delete().eq('conversation_id', conversationId);
      await _client.from('conversations').delete().eq('id', conversationId);
    } catch (e) {
      // Ignored if RLS restrictions
    }
  }
}
