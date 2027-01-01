// Models mirror the live Supabase schema on api.plazapro.shop.
// Column names are taken from the v1 app; nothing here requires a migration.

DateTime _date(dynamic v) => v == null ? DateTime.now() : DateTime.tryParse(v.toString()) ?? DateTime.now();
/// A boost that is still running. The database puts these first.
bool isBoosted(Map<String, dynamic> j) => j['featured_until'] != null && (DateTime.tryParse('${j['featured_until']}')?.isAfter(DateTime.now()) ?? false);
List<String> _strings(dynamic v) => (v as List?)?.map((e) => e.toString()).toList() ?? const [];

enum ListingKind { housing, marketplace }

class Profile {
  Profile({
    required this.id,
    this.fullName,
    this.username,
    this.avatarUrl,
    this.bio,
    this.faculty,
    this.department,
    this.level,
    this.phoneNumber,
    this.role,
    this.campusId,
    this.isVerified = false,
    this.verificationStatus = 'unverified',
    this.campusPoints = 0,
    required this.createdAt,
  });

  final String id;
  final String? fullName, username, avatarUrl, bio, faculty, department, level, phoneNumber, role, campusId;
  final bool isVerified;
  final String verificationStatus;
  final int campusPoints;
  final DateTime createdAt;
  String? rejectionReason;
  bool notificationsEnabled = true;

  String get displayName => (fullName?.trim().isNotEmpty ?? false) ? fullName! : (username ?? 'Plaza user');
  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    return parts.take(2).map((p) => p.isEmpty ? '' : p[0].toUpperCase()).join();
  }

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'] as String,
        fullName: j['full_name'] as String?,
        username: j['username'] as String?,
        avatarUrl: j['avatar_url'] as String?,
        bio: j['bio'] as String?,
        faculty: j['faculty'] as String?,
        department: j['department'] as String?,
        level: j['level']?.toString(),
        phoneNumber: j['phone_number'] as String?,
        role: j['role'] as String?,
        campusId: j['campus_id'] as String?,
        isVerified: j['is_verified'] as bool? ?? false,
        verificationStatus: j['verification_status'] as String? ?? 'unverified',
        campusPoints: j['campus_points'] as int? ?? 0,
        createdAt: _date(j['created_at']),
      )..rejectionReason = j['rejection_reason'] as String?
        ..notificationsEnabled = j['notifications_enabled'] as bool? ?? true;

  /// What anyone may see of this person. Fit to remember on the device.
  List<Map<String, Object?>> get face => [
        {
          'id': id,
          'full_name': fullName,
          'username': username,
          'avatar_url': avatarUrl,
          'department': department,
          'level': level,
          'role': role,
          'campus_id': campusId,
          'is_verified': isVerified,
          'verification_status': verificationStatus,
          'created_at': createdAt.toIso8601String(),
        }
      ];
}

/// Common surface for anything shown in a listing card.
abstract class Listing {
  String get id;
  String get ownerId;
  String get title;
  String? get description;
  int get price;
  List<String> get photos;
  String? get videoUrl;
  String? get place;
  bool get isFeatured;
  bool get isVerified;
  String get status;
  DateTime get createdAt;
  ListingKind get kind;
  String? get cover => photos.isEmpty ? null : photos.first;
}

/// What to call a post that isn't open, or null when it is.
String? statusLabel(Listing l) => switch (l.status) {
      'active' => null,
      'sold' => 'Sold',
      'rented' => 'Rented',
      'delisted' || 'rejected' => 'Removed by Plaza',
      'pending' => 'On hold',
      'pending_approval' => 'Being checked',
      _ => 'Taken down',
    };

class HousingListing extends Listing {
  HousingListing({
    required this.id,
    required this.ownerId,
    required this.title,
    this.description,
    required this.category,
    required this.price,
    this.rentPeriod = 'yearly',
    this.place,
    this.campusId,
    this.latitude,
    this.longitude,
    this.amenities = const [],
    this.houseRules,
    this.noSuddenIncrement = false,
    this.availabilityDate,
    this.takeoverFrom,
    this.takeoverUntil,
    this.photos = const [],
    this.videoUrl,
    this.status = 'active',
    this.isVerified = false,
    this.isFeatured = false,
    required this.createdAt,
  });

  @override
  final String id, ownerId, title, status;
  @override
  final String? description, place, videoUrl;
  @override
  final int price;
  @override
  final List<String> photos;
  @override
  final bool isVerified, isFeatured;
  @override
  final DateTime createdAt;
  final String category, rentPeriod;
  final String? campusId;
  final double? latitude, longitude;
  final List<String> amenities;
  final String? houseRules;
  final bool noSuddenIncrement;
  final DateTime? availabilityDate;

  /// Set when someone is passing on their room: the rent is paid until this day, and the price is for all of that time.
  final DateTime? takeoverFrom, takeoverUntil;
  bool get isTakeover => takeoverUntil != null;

  @override
  ListingKind get kind => ListingKind.housing;

  factory HousingListing.fromJson(Map<String, dynamic> j) => HousingListing(
        id: j['id'] as String,
        ownerId: j['owner_id'] as String,
        title: j['title'] as String? ?? 'Untitled',
        description: j['description'] as String?,
        category: j['category'] as String? ?? 'single_room',
        price: (j['rent_amount'] as num?)?.toInt() ?? 0,
        rentPeriod: j['rent_period'] as String? ?? 'yearly',
        place: j['address'] as String?,
        campusId: j['campus_id'] as String?,
        latitude: (j['latitude'] as num?)?.toDouble(),
        longitude: (j['longitude'] as num?)?.toDouble(),
        amenities: _strings(j['amenities']),
        houseRules: j['house_rules'] as String?,
        noSuddenIncrement: j['no_sudden_increment'] as bool? ?? false,
        availabilityDate: j['availability_date'] == null ? null : DateTime.tryParse(j['availability_date'].toString()),
        takeoverFrom: DateTime.tryParse('${j['takeover_from']}'),
        takeoverUntil: DateTime.tryParse('${j['takeover_until']}'),
        photos: _strings(j['photos']),
        videoUrl: j['video_url'] as String?,
        status: j['status'] as String? ?? 'active',
        isVerified: j['is_verified'] as bool? ?? false,
        isFeatured: isBoosted(j),
        createdAt: _date(j['created_at']),
      );
}

class MarketItem extends Listing {
  MarketItem({
    required this.id,
    required this.ownerId,
    required this.title,
    this.description,
    required this.price,
    required this.condition,
    required this.category,
    this.photos = const [],
    this.videoUrl,
    this.place,
    this.saleId,
    this.status = 'active',
    this.isFeatured = false,
    required this.createdAt,
  });

  @override
  final String id, ownerId, title, status;
  @override
  final String? description, place, videoUrl;
  @override
  final int price;
  @override
  final List<String> photos;
  @override
  final bool isFeatured;
  @override
  final DateTime createdAt;
  final String condition, category;

  /// The moving out sale it belongs to.
  final String? saleId;

  @override
  bool get isVerified => false;
  bool get isSold => status == 'sold';
  @override
  ListingKind get kind => ListingKind.marketplace;

  factory MarketItem.fromJson(Map<String, dynamic> j) => MarketItem(
        id: j['id'] as String,
        ownerId: j['seller_id'] as String,
        title: j['title'] as String? ?? 'Untitled',
        description: j['description'] as String?,
        price: (j['price'] as num?)?.toInt() ?? 0,
        condition: j['condition'] as String? ?? 'used',
        category: j['category'] as String? ?? 'other',
        photos: _strings(j['photos']),
        videoUrl: j['video_url'] as String?,
        place: j['location_text'] as String?,
        saleId: j['sale_id'] as String?,
        status: j['status'] as String? ?? 'active',
        isFeatured: isBoosted(j),
        createdAt: _date(j['created_at']),
      );
}

class Conversation {
  Conversation({
    required this.id,
    required this.listingId,
    required this.listingType,
    required this.participant1,
    required this.participant2,
    this.lastMessageText,
    this.lastMessageSenderId,
    this.lastMessageAt,
    required this.createdAt,
  });

  final String id, listingId, listingType, participant1, participant2;
  final String? lastMessageText, lastMessageSenderId;
  final DateTime? lastMessageAt;
  final DateTime createdAt;

  /// Who and what a chat is about, fit to remember on the phone. What was said stays on the server: the space only
  /// says there was something.
  Map<String, Object?> get kept => {
        'id': id,
        'listing_id': listingId,
        'listing_type': listingType,
        'participant_1': participant1,
        'participant_2': participant2,
        if (lastMessageText != null) 'last_message_text': ' ',
        'last_message_at': lastMessageAt?.toIso8601String(),
        'created_at': createdAt.toIso8601String(),
      };

  String otherUser(String me) => participant1 == me ? participant2 : participant1;
  DateTime get sortKey => lastMessageAt ?? createdAt;

  factory Conversation.fromJson(Map<String, dynamic> j) => Conversation(
        id: j['id'] as String,
        listingId: j['listing_id'] as String? ?? '',
        listingType: j['listing_type'] as String? ?? 'marketplace',
        participant1: j['participant_1'] as String,
        participant2: j['participant_2'] as String,
        lastMessageText: j['last_message_text'] as String?,
        lastMessageSenderId: j['last_message_sender_id'] as String?,
        lastMessageAt: j['last_message_at'] == null ? null : _date(j['last_message_at']),
        createdAt: _date(j['created_at']),
      );
}

class Message {
  Message({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.content,
    this.isRead = false,
    this.mediaUrl,
    this.replyTo,
    required this.createdAt,
  });

  final String id, conversationId, senderId, content;
  final bool isRead;

  /// The message this one answers.
  final String? mediaUrl, replyTo;
  final DateTime createdAt;

  factory Message.fromJson(Map<String, dynamic> j) => Message(
        id: j['id'] as String,
        conversationId: j['conversation_id'] as String,
        senderId: j['sender_id'] as String,
        content: j['content'] as String? ?? '',
        isRead: j['is_read'] as bool? ?? false,
        mediaUrl: j['media_url'] as String?,
        replyTo: j['reply_to'] as String?,
        createdAt: _date(j['created_at']),
      );
}

class Favorite {
  Favorite({required this.listingId, required this.listingType});
  final String listingId, listingType;
  String get key => '$listingType:$listingId';

  factory Favorite.fromJson(Map<String, dynamic> j) =>
      Favorite(listingId: j['listing_id'] as String, listingType: j['listing_type'] as String);
}

class KycSubmission {
  KycSubmission({required this.status, this.kind, this.verifiedAs, this.hostRefused = false, this.submittedAt, this.rejectionReason});
  final String status; // pending | approved | verified | rejected
  final String? kind; // student | resident | host

  /// What they are already verified as, while an application to be a host is being checked.
  final String? verifiedAs;
  final bool hostRefused;
  final DateTime? submittedAt;
  final String? rejectionReason;

  bool get isHost => kind == 'host' && {'approved', 'verified'}.contains(status);

  factory KycSubmission.fromJson(Map<String, dynamic> j) => KycSubmission(
        status: j['status'] as String? ?? 'pending',
        kind: j['kind'] as String?,
        verifiedAs: j['verified_as'] as String?,
        hostRefused: j['host_refused_at'] != null,
        submittedAt: j['submitted_at'] == null ? null : DateTime.tryParse(j['submitted_at'].toString()),
        rejectionReason: j['rejection_reason'] as String?,
      );
}

enum VerificationState { unverified, pending, verified, rejected }
