enum EventCategory {
  dinner, // Dinners & Award Nights 🥂
  party, // Parties & Socials 🪩
  academic, // Tutorials & Workshops 📚
  tech, // Tech & Hackathons 💻
  sports, // Sports & Esports ⚽
  faith, // Faith & Gospel Concerts 🙏
  other,
}

extension EventCategoryX on EventCategory {
  String get displayName {
    switch (this) {
      case EventCategory.dinner:
        return 'Dinners & Awards';
      case EventCategory.party:
        return 'Parties & Socials';
      case EventCategory.academic:
        return 'Tutorials & Study';
      case EventCategory.tech:
        return 'Tech & Hackathons';
      case EventCategory.sports:
        return 'Sports & Games';
      case EventCategory.faith:
        return 'Faith & Concerts';
      case EventCategory.other:
        return 'Campus Meetups';
    }
  }

  static EventCategory fromString(String val) {
    switch (val.toLowerCase()) {
      case 'dinner':
        return EventCategory.dinner;
      case 'party':
        return EventCategory.party;
      case 'academic':
        return EventCategory.academic;
      case 'tech':
        return EventCategory.tech;
      case 'sports':
        return EventCategory.sports;
      case 'faith':
        return EventCategory.faith;
      default:
        return EventCategory.other;
    }
  }
}

class CampusEvent {
  final String id;
  final String organizerId;
  final String campusId;
  final String organizerName;
  final String? organizerAvatar;
  final bool isOrganizerVerified;
  final String title;
  final String description;
  final EventCategory category;
  final String venue;
  final DateTime eventDate;
  final String? timeString;
  final String bannerUrl;
  final bool isFree;
  final int regularPrice;
  final int vipPrice;
  final int capacity;
  final int attendeesCount;
  final String status; // 'active', 'pending_approval', 'ended'
  final DateTime createdAt;

  CampusEvent({
    required this.id,
    required this.organizerId,
    this.campusId = 'fulafia',
    required this.organizerName,
    this.organizerAvatar,
    this.isOrganizerVerified = true,
    required this.title,
    required this.description,
    required this.category,
    required this.venue,
    required this.eventDate,
    this.timeString,
    required this.bannerUrl,
    required this.isFree,
    this.regularPrice = 0,
    this.vipPrice = 0,
    this.capacity = 200,
    this.attendeesCount = 0,
    this.status = 'active',
    required this.createdAt,
  });

  factory CampusEvent.fromJson(Map<String, dynamic> json) {
    return CampusEvent(
      id: json['id'] as String? ?? '',
      organizerId: json['organizer_id'] as String? ?? '',
      campusId: json['campus_id'] as String? ?? 'fulafia',
      organizerName: json['organizer_name'] as String? ?? 'Campus Org',
      organizerAvatar: json['organizer_avatar'] as String?,
      isOrganizerVerified: json['is_organizer_verified'] as bool? ?? true,
      title: json['title'] as String? ?? 'Campus Event',
      description: json['description'] as String? ?? '',
      category: EventCategoryX.fromString(json['category'] as String? ?? 'other'),
      venue: json['venue'] as String? ?? 'Main Auditorium',
      eventDate: json['event_date'] != null
          ? DateTime.tryParse(json['event_date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      timeString: json['time_string'] as String? ?? '4:00 PM',
      bannerUrl: json['banner_url'] as String? ??
          'https://images.unsplash.com/photo-1511578314322-379afb476865?w=800&q=80',
      isFree: json['is_free'] as bool? ?? true,
      regularPrice: (json['regular_price'] as num?)?.toInt() ?? 0,
      vipPrice: (json['vip_price'] as num?)?.toInt() ?? 0,
      capacity: (json['capacity'] as num?)?.toInt() ?? 200,
      attendeesCount: (json['attendees_count'] as num?)?.toInt() ?? 0,
      status: json['status'] as String? ?? 'active',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'organizer_id': organizerId,
      'campus_id': campusId,
      'organizer_name': organizerName,
      'organizer_avatar': organizerAvatar,
      'is_organizer_verified': isOrganizerVerified,
      'title': title,
      'description': description,
      'category': category.name,
      'venue': venue,
      'event_date': eventDate.toIso8601String(),
      'time_string': timeString,
      'banner_url': bannerUrl,
      'is_free': isFree,
      'regular_price': regularPrice,
      'vip_price': vipPrice,
      'capacity': capacity,
      'attendees_count': attendeesCount,
      'status': status,
      'created_at': createdAt.toIso8601String(),
    };
  }

  CampusEvent copyWith({
    String? id,
    String? organizerId,
    String? campusId,
    String? organizerName,
    String? organizerAvatar,
    bool? isOrganizerVerified,
    String? title,
    String? description,
    EventCategory? category,
    String? venue,
    DateTime? eventDate,
    String? timeString,
    String? bannerUrl,
    bool? isFree,
    int? regularPrice,
    int? vipPrice,
    int? capacity,
    int? attendeesCount,
    String? status,
    DateTime? createdAt,
  }) {
    return CampusEvent(
      id: id ?? this.id,
      organizerId: organizerId ?? this.organizerId,
      campusId: campusId ?? this.campusId,
      organizerName: organizerName ?? this.organizerName,
      organizerAvatar: organizerAvatar ?? this.organizerAvatar,
      isOrganizerVerified: isOrganizerVerified ?? this.isOrganizerVerified,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      venue: venue ?? this.venue,
      eventDate: eventDate ?? this.eventDate,
      timeString: timeString ?? this.timeString,
      bannerUrl: bannerUrl ?? this.bannerUrl,
      isFree: isFree ?? this.isFree,
      regularPrice: regularPrice ?? this.regularPrice,
      vipPrice: vipPrice ?? this.vipPrice,
      capacity: capacity ?? this.capacity,
      attendeesCount: attendeesCount ?? this.attendeesCount,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

class EventTicket {
  final String id;
  final String eventId;
  final String eventTitle;
  final String venue;
  final DateTime eventDate;
  final String? timeString;
  final String bannerUrl;
  final String userId;
  final String userName;
  final String ticketType; // 'free_rsvp', 'regular', 'vip'
  final int pricePaid;
  final String ticketCode; // e.g. PLZ-EVT-9042
  final String status; // 'valid', 'used', 'cancelled'
  final DateTime purchasedAt;
  final String? claimToken;
  final String? claimedByUserId;
  final String? transferredFromUserId;
  final String? securityHash;
  final DateTime? checkInAt;
  final String? checkInGate;

  EventTicket({
    required this.id,
    required this.eventId,
    required this.eventTitle,
    required this.venue,
    required this.eventDate,
    this.timeString,
    required this.bannerUrl,
    required this.userId,
    required this.userName,
    required this.ticketType,
    required this.pricePaid,
    required this.ticketCode,
    this.status = 'valid',
    required this.purchasedAt,
    this.claimToken,
    this.claimedByUserId,
    this.transferredFromUserId,
    this.securityHash,
    this.checkInAt,
    this.checkInGate,
  });

  bool get isTransferred => transferredFromUserId != null;
  bool get isClaimed => claimedByUserId != null;

  factory EventTicket.fromJson(Map<String, dynamic> json) {
    return EventTicket(
      id: json['id'] as String? ?? '',
      eventId: json['event_id'] as String? ?? '',
      eventTitle: json['event_title'] as String? ?? 'Campus Event',
      venue: json['venue'] as String? ?? 'Campus Auditorium',
      eventDate: json['event_date'] != null
          ? DateTime.tryParse(json['event_date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      timeString: json['time_string'] as String? ?? '4:00 PM',
      bannerUrl: json['banner_url'] as String? ?? '',
      userId: json['user_id'] as String? ?? '',
      userName: json['user_name'] as String? ?? 'Student',
      ticketType: json['ticket_type'] as String? ?? 'free_rsvp',
      pricePaid: (json['price_paid'] as num?)?.toInt() ?? 0,
      ticketCode: json['ticket_code'] as String? ?? 'PLZ-EVT-0000',
      status: json['status'] as String? ?? 'valid',
      purchasedAt: json['purchased_at'] != null
          ? DateTime.tryParse(json['purchased_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      claimToken: json['claim_token'] as String?,
      claimedByUserId: json['claimed_by_user_id'] as String?,
      transferredFromUserId: json['transferred_from_user_id'] as String?,
      securityHash: json['security_hash'] as String?,
      checkInAt: json['check_in_at'] != null
          ? DateTime.tryParse(json['check_in_at'].toString())
          : null,
      checkInGate: json['check_in_gate'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'event_id': eventId,
      'event_title': eventTitle,
      'venue': venue,
      'event_date': eventDate.toIso8601String(),
      'time_string': timeString,
      'banner_url': bannerUrl,
      'user_id': userId,
      'user_name': userName,
      'ticket_type': ticketType,
      'price_paid': pricePaid,
      'ticket_code': ticketCode,
      'status': status,
      'purchased_at': purchasedAt.toIso8601String(),
      if (claimToken != null) 'claim_token': claimToken,
      if (claimedByUserId != null) 'claimed_by_user_id': claimedByUserId,
      if (transferredFromUserId != null) 'transferred_from_user_id': transferredFromUserId,
      if (securityHash != null) 'security_hash': securityHash,
      if (checkInAt != null) 'check_in_at': checkInAt!.toIso8601String(),
      if (checkInGate != null) 'check_in_gate': checkInGate,
    };
  }

  EventTicket copyWith({
    String? id,
    String? eventId,
    String? eventTitle,
    String? venue,
    DateTime? eventDate,
    String? timeString,
    String? bannerUrl,
    String? userId,
    String? userName,
    String? ticketType,
    int? pricePaid,
    String? ticketCode,
    String? status,
    DateTime? purchasedAt,
    String? claimToken,
    String? claimedByUserId,
    String? transferredFromUserId,
    String? securityHash,
    DateTime? checkInAt,
    String? checkInGate,
  }) {
    return EventTicket(
      id: id ?? this.id,
      eventId: eventId ?? this.eventId,
      eventTitle: eventTitle ?? this.eventTitle,
      venue: venue ?? this.venue,
      eventDate: eventDate ?? this.eventDate,
      timeString: timeString ?? this.timeString,
      bannerUrl: bannerUrl ?? this.bannerUrl,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      ticketType: ticketType ?? this.ticketType,
      pricePaid: pricePaid ?? this.pricePaid,
      ticketCode: ticketCode ?? this.ticketCode,
      status: status ?? this.status,
      purchasedAt: purchasedAt ?? this.purchasedAt,
      claimToken: claimToken ?? this.claimToken,
      claimedByUserId: claimedByUserId ?? this.claimedByUserId,
      transferredFromUserId: transferredFromUserId ?? this.transferredFromUserId,
      securityHash: securityHash ?? this.securityHash,
      checkInAt: checkInAt ?? this.checkInAt,
      checkInGate: checkInGate ?? this.checkInGate,
    );
  }
}

class TicketCheckInResult {
  final bool success;
  final String status; // 'admitted', 'already_used', 'invalid', 'wrong_event'
  final String message;
  final String? attendeeName;
  final String? ticketType;
  final String? ticketCode;
  final DateTime? checkInAt;
  final String? checkInGate;

  const TicketCheckInResult({
    required this.success,
    required this.status,
    required this.message,
    this.attendeeName,
    this.ticketType,
    this.ticketCode,
    this.checkInAt,
    this.checkInGate,
  });

  factory TicketCheckInResult.fromJson(Map<String, dynamic> json) {
    return TicketCheckInResult(
      success: json['success'] as bool? ?? false,
      status: json['status'] as String? ?? 'invalid',
      message: json['message'] as String? ?? '',
      attendeeName: json['attendee_name'] as String?,
      ticketType: json['ticket_type'] as String?,
      ticketCode: json['ticket_code'] as String?,
      checkInAt: json['check_in_at'] != null
          ? DateTime.tryParse(json['check_in_at'].toString())
          : null,
      checkInGate: json['check_in_gate'] as String?,
    );
  }
}
