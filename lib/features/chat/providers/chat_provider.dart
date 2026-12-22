import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/chat_model.dart';
import '../repositories/chat_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final userConversationsStreamProvider = StreamProvider.autoDispose<List<Conversation>>((ref) {
  final user = ref.watch(authUserProvider).value;
  if (user == null) return Stream.value([]);

  final repo = ref.watch(chatRepositoryProvider);
  return repo.streamUserConversations(user.id);
});

class EnrichedConversation {
  final Conversation conversation;
  final dynamic otherUser;
  final ChatListingInfo? listingInfo;
  final ChatMessage? lastMessage;

  EnrichedConversation({
    required this.conversation,
    this.otherUser,
    this.listingInfo,
    this.lastMessage,
  });
}

final enrichedConversationsProvider = FutureProvider.autoDispose<List<EnrichedConversation>>((ref) async {
  final conversationsAsync = ref.watch(userConversationsStreamProvider);
  if (!conversationsAsync.hasValue) return [];
  
  final conversations = conversationsAsync.value!;
  if (conversations.isEmpty) return [];
  
  final client = Supabase.instance.client;
  final currentUser = ref.read(authUserProvider).value;
  if (currentUser == null) return [];
  
  final otherUserIds = conversations.map((c) => 
      c.participant1 == currentUser.id ? c.participant2 : c.participant1
  ).toSet().toList();
  
  // 1. Check which conversations already have last_message_text
  final messagesMap = <String, ChatMessage>{};
  final missingMessageConvIds = <String>[];

  for (final c in conversations) {
    if (c.lastMessageText != null && c.lastMessageText!.isNotEmpty) {
      messagesMap[c.id] = ChatMessage(
        id: 'conv-${c.id}',
        conversationId: c.id,
        senderId: c.lastMessageSenderId ?? '',
        content: c.lastMessageText!,
        isRead: true,
        createdAt: c.lastMessageAt ?? c.createdAt,
      );
    } else {
      missingMessageConvIds.add(c.id);
    }
  }

  // 2. Fetch profiles, missing messages, and listings concurrently in parallel
  final housingIds = conversations.where((c) => c.listingType == 'housing').map((c) => c.listingId).toSet().toList();
  final marketIds = conversations.where((c) => c.listingType == 'marketplace').map((c) => c.listingId).toSet().toList();

  final profilesFuture = otherUserIds.isNotEmpty 
      ? client.from('profiles').select('id, full_name, avatar_url, role, is_verified, verification_status, faculty, department, level, bio, campus_id, created_at').inFilter('id', otherUserIds)
      : Future.value(<dynamic>[]);

  final missingMessagesFuture = missingMessageConvIds.isNotEmpty
      ? client.from('messages')
          .select()
          .inFilter('conversation_id', missingMessageConvIds)
          .order('created_at', ascending: false)
          .limit(missingMessageConvIds.length * 5)
      : Future.value(<dynamic>[]);

  final housingFuture = housingIds.isNotEmpty
      ? client.from('listings').select('id, title, rent_amount, rent_period, photos').inFilter('id', housingIds)
      : Future.value(<dynamic>[]);

  final marketFuture = marketIds.isNotEmpty
      ? client.from('marketplace_listings').select('id, title, price, photos').inFilter('id', marketIds)
      : Future.value(<dynamic>[]);

  final results = await Future.wait([
    profilesFuture,
    missingMessagesFuture,
    housingFuture,
    marketFuture,
  ]);

  final profilesRes = results[0];
  final missingMessagesRes = results[1];
  final housingRes = results[2];
  final marketRes = results[3];

  final profilesMap = {for (var p in profilesRes) p['id'] as String: p};

  for (var m in missingMessagesRes) {
    final msg = ChatMessage.fromJson(m);
    if (!messagesMap.containsKey(msg.conversationId)) {
      messagesMap[msg.conversationId] = msg;
    }
  }

  final listingsMap = <String, ChatListingInfo>{};
  for (var h in housingRes) {
    final photos = h['photos'] as List<dynamic>?;
    listingsMap[h['id'] as String] = ChatListingInfo(
      id: h['id'] as String,
      title: h['title'] as String? ?? 'Housing Listing',
      price: h['rent_amount'] as int? ?? 0,
      priceUnit: h['rent_period'] == 'yearly' ? 'yr' : 'mo',
      photoUrl: photos != null && photos.isNotEmpty ? photos.first as String : null,
      type: 'housing',
    );
  }

  for (var m in marketRes) {
    final photos = m['photos'] as List<dynamic>?;
    listingsMap[m['id'] as String] = ChatListingInfo(
      id: m['id'] as String,
      title: m['title'] as String? ?? 'Marketplace Item',
      price: m['price'] as int? ?? 0,
      photoUrl: photos != null && photos.isNotEmpty ? photos.first as String : null,
      type: 'marketplace',
    );
  }

  // Assemble enriched conversations
  return conversations.map((c) {
    final otherUserId = c.participant1 == currentUser.id ? c.participant2 : c.participant1;
    return EnrichedConversation(
      conversation: c,
      otherUser: profilesMap[otherUserId],
      listingInfo: listingsMap[c.listingId],
      lastMessage: messagesMap[c.id],
    );
  }).toList();
});

final chatMessagesStreamProvider =
    StreamProvider.autoDispose.family<List<ChatMessage>, String>((ref, conversationId) {
      final repo = ref.watch(chatRepositoryProvider);
      return repo.streamMessages(conversationId);
    });

final unreadMessagesCountProvider = StreamProvider.autoDispose<int>((ref) {
  final user = ref.watch(authUserProvider).value;
  if (user == null) return Stream.value(0);

  final repo = ref.watch(chatRepositoryProvider);
  return repo.streamUnreadCount(user.id);
});

final conversationByIdProvider = Provider.autoDispose.family<AsyncValue<Conversation>, String>((ref, id) {
  final conversationsAsync = ref.watch(userConversationsStreamProvider);
  return conversationsAsync.whenData((conversations) {
    return conversations.firstWhere((c) => c.id == id, orElse: () => throw Exception('Conversation not found'));
  });
});

class ChatListingInfo {
  final String id;
  final String title;
  final int price;
  final String? priceUnit;
  final String? photoUrl;
  final String type; // housing or marketplace

  ChatListingInfo({
    required this.id,
    required this.title,
    required this.price,
    this.priceUnit,
    this.photoUrl,
    required this.type,
  });
}

final conversationListingInfoProvider = FutureProvider.family<ChatListingInfo?, String>((ref, id) async {
  final convAsync = ref.watch(conversationByIdProvider(id));
  final conv = convAsync.value;
  if (conv == null) return null;

  final client = Supabase.instance.client;
  if (conv.listingType == 'housing') {
    final res = await client.from('listings').select('id, title, rent_amount, rent_period, photos').eq('id', conv.listingId).maybeSingle();
    if (res == null) return null;
    final photos = res['photos'] as List<dynamic>?;
    return ChatListingInfo(
      id: res['id'] as String,
      title: res['title'] as String? ?? 'Housing Listing',
      price: res['rent_amount'] as int? ?? 0,
      priceUnit: res['rent_period'] == 'yearly' ? 'yr' : 'mo',
      photoUrl: photos != null && photos.isNotEmpty ? photos.first as String : null,
      type: 'housing',
    );
  } else {
    final res = await client.from('marketplace_listings').select('id, title, price, photos').eq('id', conv.listingId).maybeSingle();
    if (res == null) return null;
    final photos = res['photos'] as List<dynamic>?;
    return ChatListingInfo(
      id: res['id'] as String,
      title: res['title'] as String? ?? 'Marketplace Item',
      price: res['price'] as int? ?? 0,
      photoUrl: photos != null && photos.isNotEmpty ? photos.first as String : null,
      type: 'marketplace',
    );
  }
});

final conversationSellerIdProvider = FutureProvider.family<String?, String>((ref, id) async {
  final convAsync = ref.watch(conversationByIdProvider(id));
  final conv = convAsync.value;
  if (conv == null) return null;

  return await _fetchSellerId(conv.listingId, conv.listingType);
});

Future<String?> _fetchSellerId(String listingId, String listingType) async {
  final client = Supabase.instance.client;
  if (listingType == 'housing') {
    final res = await client.from('listings').select('owner_id').eq('id', listingId).maybeSingle();
    return res?['owner_id'] as String?;
  } else {
    final res = await client.from('marketplace_listings').select('seller_id').eq('id', listingId).maybeSingle();
    return res?['seller_id'] as String?;
  }
}

class StartChatController extends StateNotifier<AsyncValue<String?>> {
  final ChatRepository _repo;
  final Ref _ref;

  StartChatController(this._repo, this._ref)
    : super(const AsyncValue.data(null));

  Future<String?> startChat({
    required String listingId,
    required String listingType,
    required String ownerId,
    String? initialMessage,
  }) async {
    state = const AsyncValue.loading();
    final user = _ref.read(authUserProvider).value;
    if (user == null) {
      state = AsyncValue.error('User not authenticated', StackTrace.current);
      return null;
    }

    if (user.id == ownerId) {
      state = AsyncValue.error('Cannot chat with yourself', StackTrace.current);
      return null;
    }

    try {
      final conv = await _repo.getOrCreateConversation(
        listingId: listingId,
        listingType: listingType,
        currentUserId: user.id,
        ownerId: ownerId,
      );
      if (initialMessage != null && initialMessage.isNotEmpty) {
        await _repo.sendMessage(conv.id, user.id, initialMessage);
      }
      state = AsyncValue.data(conv.id);
      return conv.id;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return null;
    }
  }
}

final startChatControllerProvider =
    StateNotifierProvider<StartChatController, AsyncValue<String?>>((ref) {
      return StartChatController(ref.watch(chatRepositoryProvider), ref);
    });

final conversationLastMessageProvider =
    FutureProvider.family<ChatMessage?, String>((ref, conversationId) async {
  final repo = ref.watch(chatRepositoryProvider);
  return repo.getLastMessage(conversationId);
});
