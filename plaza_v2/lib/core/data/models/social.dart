// Roommates and events, mirroring v1's roommate_requests, roommate_handshakes,
// campus_events and event_tickets tables.

import 'models.dart' show isBoosted;

DateTime _d(dynamic v) => v == null ? DateTime.now() : DateTime.tryParse(v.toString()) ?? DateTime.now();

class Habits {
  const Habits({
    this.sleep = 'flexible',
    this.cleanliness = 'moderate',
    this.studyNoise = 'flexible',
    this.visitors = 'weekends_only',
    this.cooking = 'cook_separate',
    this.lifestyle = 'non_smoker',
    this.genderPref = 'any',
  });
  final String sleep, cleanliness, studyNoise, visitors, cooking, lifestyle, genderPref;

  static const options = <String, Map<String, String>>{
    'sleep': {'early_bird': 'Early bird', 'night_owl': 'Night owl', 'flexible': 'Flexible'},
    'cleanliness': {'neat': 'Very neat', 'moderate': 'Tidy enough', 'relaxed': 'Relaxed'},
    'study_noise': {'silent': 'Silent study', 'music_ok': 'Music is fine', 'flexible': 'Flexible'},
    'visitors': {'no_overnight': 'No overnight guests', 'weekends_only': 'Weekends only', 'welcome': 'Guests welcome'},
    'cooking': {'cook_together': 'Cook together', 'cook_separate': 'Cook separately', 'takeout': 'Mostly buy food'},
    'lifestyle': {'non_smoker': 'Non-smoker', 'non_drinker': 'Non-drinker', 'any': 'No preference'},
    'gender_pref': {'male_only': 'Male only', 'female_only': 'Female only', 'any': 'Any gender'},
  };
  static const questions = {
    'sleep': 'When do you sleep?',
    'cleanliness': 'How tidy are you?',
    'study_noise': 'How do you study?',
    'visitors': 'Visitors?',
    'cooking': 'Food?',
    'lifestyle': 'Smoking & drinking',
    'gender_pref': 'Roommate gender',
  };
  static const _flex = {'flexible', 'any', 'moderate'};

  Map<String, String> toJson() => {
        'sleep': sleep,
        'cleanliness': cleanliness,
        'study_noise': studyNoise,
        'visitors': visitors,
        'cooking': cooking,
        'lifestyle': lifestyle,
        'gender_pref': genderPref,
      };

  factory Habits.fromJson(Map<String, dynamic>? j) => j == null
      ? const Habits()
      : Habits(
          sleep: j['sleep'] as String? ?? 'flexible',
          cleanliness: j['cleanliness'] as String? ?? 'moderate',
          studyNoise: j['study_noise'] as String? ?? 'flexible',
          visitors: j['visitors'] as String? ?? 'weekends_only',
          cooking: j['cooking'] as String? ?? 'cook_separate',
          lifestyle: j['lifestyle'] as String? ?? 'non_smoker',
          genderPref: j['gender_pref'] as String? ?? 'any',
        );

  Habits copyWithKey(String key, String value) {
    final m = toJson()..[key] = value;
    return Habits.fromJson(m);
  }

  /// 0–100 score. An exact match scores full points; a match where either
  /// side is flexible scores 60%; a clash scores 0.
  ({int score, List<String> shared}) compare(Habits other) {
    final a = toJson(), b = other.toJson();
    var total = 0.0;
    final shared = <String>[];
    for (final k in a.keys) {
      if (k == 'gender_pref') continue;
      if (a[k] == b[k]) {
        total += 1;
        shared.add(options[k]![a[k]] ?? a[k]!);
      } else if (_flex.contains(a[k]) || _flex.contains(b[k])) {
        total += .6;
      }
    }
    return (score: (total / (a.length - 1) * 100).round(), shared: shared);
  }
}

class RoommatePost {
  RoommatePost({
    required this.id,
    required this.userId,
    this.userName,
    this.userAvatar,
    this.gender,
    this.department,
    this.level,
    required this.hasRoom,
    this.roomType,
    this.preferredLocation,
    this.budgetMax = 0,
    this.moveInTimeline,
    this.habits = const Habits(),
    this.bioNote,
    this.photos = const [],
    this.isVerified = false,
    this.status = 'active',
    this.boosted = false,
    required this.createdAt,
  });

  final String id, userId, status;
  final String? userName, userAvatar, gender, department, level, roomType, preferredLocation, moveInTimeline, bioNote;
  final bool hasRoom, isVerified, boosted;
  final int budgetMax;
  final Habits habits;
  final List<String> photos;
  final DateTime createdAt;

  factory RoommatePost.fromJson(Map<String, dynamic> j) => RoommatePost(
        id: j['id'] as String,
        userId: j['user_id'] as String,
        userName: j['user_name'] as String?,
        userAvatar: j['user_avatar'] as String?,
        gender: j['gender'] as String?,
        department: j['department'] as String?,
        level: j['level']?.toString(),
        hasRoom: j['has_room'] as bool? ?? false,
        roomType: j['room_type'] as String?,
        preferredLocation: j['preferred_location'] as String?,
        budgetMax: (j['budget_max'] as num?)?.toInt() ?? 0,
        moveInTimeline: j['move_in_timeline'] as String?,
        habits: Habits.fromJson(j['habits'] is Map ? Map<String, dynamic>.from(j['habits'] as Map) : null),
        bioNote: j['bio_note'] as String?,
        photos: (j['photos'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        isVerified: j['is_verified'] as bool? ?? false,
        boosted: isBoosted(j),
        status: j['status'] as String? ?? 'active',
        createdAt: _d(j['created_at']),
      );
}

class Handshake {
  Handshake({
    required this.id,
    required this.requestId,
    required this.senderId,
    required this.receiverId,
    required this.status,
    this.introNote,
    this.score = 0,
    this.shared = const [],
    this.senderName,
    this.senderAvatar,
    this.senderPhone,
    this.receiverName,
    this.receiverAvatar,
    this.receiverPhone,
    required this.createdAt,
  });

  final String id, requestId, senderId, receiverId, status;
  final String? introNote, senderName, senderAvatar, senderPhone, receiverName, receiverAvatar, receiverPhone;
  final int score;
  final List<String> shared;
  final DateTime createdAt;

  factory Handshake.fromJson(Map<String, dynamic> j) {
    final s = j['sender'] as Map<String, dynamic>?;
    final r = j['receiver'] as Map<String, dynamic>?;
    return Handshake(
      id: j['id'] as String,
      requestId: j['request_id'] as String? ?? '',
      senderId: j['sender_id'] as String,
      receiverId: j['receiver_id'] as String,
      status: j['status'] as String? ?? 'pending',
      introNote: j['intro_note'] as String?,
      score: (j['compatibility_score'] as num?)?.toInt() ?? 0,
      shared: (j['shared_highlights'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      senderName: s?['full_name'] as String?,
      senderAvatar: s?['avatar_url'] as String?,
      senderPhone: s?['phone_number'] as String?,
      receiverName: r?['full_name'] as String?,
      receiverAvatar: r?['avatar_url'] as String?,
      receiverPhone: r?['phone_number'] as String?,
      createdAt: _d(j['created_at']),
    );
  }
}

const eventCategories = {
  null: 'All',
  'party': 'Parties',
  'academic': 'Academic',
  'tech': 'Tech',
  'sports': 'Sports',
  'faith': 'Faith',
  'dinner': 'Dinners',
  'other': 'Other',
};

class CampusEvent {
  CampusEvent({
    required this.id,
    required this.organizerId,
    this.organizerName,
    this.organizerAvatar,
    this.organizerVerified = false,
    required this.title,
    this.description,
    required this.category,
    required this.venue,
    required this.eventDate,
    this.timeString,
    this.bannerUrl,
    this.isFree = true,
    this.regularPrice = 0,
    this.vipPrice = 0,
    this.capacity = 0,
    this.attendees = 0,
    this.status = 'active',
    this.boosted = false,
  });

  final String id, organizerId, title, category, venue, status;
  final String? organizerName, organizerAvatar, description, timeString, bannerUrl;
  final bool organizerVerified, isFree, boosted;
  final DateTime eventDate;
  final int regularPrice, vipPrice, capacity, attendees;

  bool get soldOut => capacity > 0 && attendees >= capacity;
  bool get isPast => eventDate.isBefore(DateTime.now().subtract(const Duration(hours: 12)));

  factory CampusEvent.fromJson(Map<String, dynamic> j) => CampusEvent(
        id: j['id'] as String,
        organizerId: j['organizer_id'] as String,
        organizerName: j['organizer_name'] as String?,
        organizerAvatar: j['organizer_avatar'] as String?,
        organizerVerified: j['is_organizer_verified'] as bool? ?? false,
        title: j['title'] as String? ?? 'Untitled event',
        description: j['description'] as String?,
        category: j['category'] as String? ?? 'other',
        venue: j['venue'] as String? ?? 'On campus',
        eventDate: _d(j['event_date']),
        timeString: j['time_string'] as String?,
        bannerUrl: j['banner_url'] as String?,
        isFree: j['is_free'] as bool? ?? true,
        regularPrice: (j['regular_price'] as num?)?.toInt() ?? 0,
        vipPrice: (j['vip_price'] as num?)?.toInt() ?? 0,
        capacity: (j['capacity'] as num?)?.toInt() ?? 0,
        attendees: (j['attendees_count'] as num?)?.toInt() ?? 0,
        boosted: isBoosted(j),
        status: j['status'] as String? ?? 'active',
      );
}

class EventTicket {
  EventTicket({
    required this.id,
    required this.eventId,
    required this.eventTitle,
    this.venue,
    required this.eventDate,
    this.timeString,
    this.bannerUrl,
    this.ticketType = 'regular',
    this.pricePaid = 0,
    required this.code,
    this.status = 'valid',
    this.checkInAt,
  });

  final String id, eventId, eventTitle, ticketType, code, status;
  final String? venue, timeString, bannerUrl;
  final DateTime eventDate;
  final DateTime? checkInAt;
  final int pricePaid;

  factory EventTicket.fromJson(Map<String, dynamic> j) => EventTicket(
        id: j['id'] as String,
        eventId: j['event_id'] as String,
        eventTitle: j['event_title'] as String? ?? 'Event',
        venue: j['venue'] as String?,
        eventDate: _d(j['event_date']),
        timeString: j['time_string'] as String?,
        bannerUrl: j['banner_url'] as String?,
        ticketType: j['ticket_type'] as String? ?? 'regular',
        pricePaid: (j['price_paid'] as num?)?.toInt() ?? 0,
        code: j['ticket_code'] as String? ?? '',
        status: j['status'] as String? ?? 'valid',
        checkInAt: j['check_in_at'] == null ? null : DateTime.tryParse(j['check_in_at'].toString()),
      );
}
