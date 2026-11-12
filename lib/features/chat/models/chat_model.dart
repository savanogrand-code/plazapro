class Conversation {
  final String id;
  final String listingId;
  final String listingType; // housing or marketplace
  final String participant1;
  final String participant2;
  final DateTime? lastMessageAt;
  final DateTime createdAt;
  final String? lastMessageText;
  final String? lastMessageSenderId;

  Conversation({
    required this.id,
    required this.listingId,
    required this.listingType,
    required this.participant1,
    required this.participant2,
    this.lastMessageAt,
    required this.createdAt,
    this.lastMessageText,
    this.lastMessageSenderId,
  });

  Conversation copyWith({
    String? id,
    String? listingId,
    String? listingType,
    String? participant1,
    String? participant2,
    DateTime? lastMessageAt,
    DateTime? createdAt,
    String? lastMessageText,
    String? lastMessageSenderId,
  }) {
    return Conversation(
      id: id ?? this.id,
      listingId: listingId ?? this.listingId,
      listingType: listingType ?? this.listingType,
      participant1: participant1 ?? this.participant1,
      participant2: participant2 ?? this.participant2,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      createdAt: createdAt ?? this.createdAt,
      lastMessageText: lastMessageText ?? this.lastMessageText,
      lastMessageSenderId: lastMessageSenderId ?? this.lastMessageSenderId,
    );
  }

  factory Conversation.fromJson(Map<String, dynamic> json) {
    return Conversation(
      id: json['id'] as String,
      listingId: json['listing_id'] as String,
      listingType: json['listing_type'] as String,
      participant1: json['participant_1'] as String,
      participant2: json['participant_2'] as String,
      lastMessageAt: json['last_message_at'] != null
          ? DateTime.parse(json['last_message_at'] as String)
          : null,
      createdAt: DateTime.parse(json['created_at'] as String),
      lastMessageText: json['last_message_text'] as String?,
      lastMessageSenderId: json['last_message_sender_id'] as String?,
    );
  }
}

class ChatMessage {
  final String id;
  final String conversationId;
  final String senderId;
  final String content;
  final bool isRead;
  final DateTime createdAt;
  final String? mediaUrl;
  final String? mediaType;

  ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.content,
    this.isRead = false,
    required this.createdAt,
    this.mediaUrl,
    this.mediaType,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as String,
      conversationId: json['conversation_id'] as String,
      senderId: json['sender_id'] as String,
      content: json['content'] as String,
      isRead: json['is_read'] as bool? ?? false,
      createdAt: DateTime.parse(json['created_at'] as String),
      mediaUrl: json['media_url'] as String?,
      mediaType: json['media_type'] as String?,
    );
  }
}
