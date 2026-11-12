class RoommateHabits {
  final String sleep; // 'early_bird' | 'night_owl' | 'flexible'
  final String cleanliness; // 'neat' | 'moderate' | 'relaxed'
  final String studyNoise; // 'silent' | 'music_ok' | 'flexible'
  final String visitors; // 'no_overnight' | 'weekends_only' | 'welcome'
  final String cooking; // 'cook_together' | 'cook_separate' | 'takeout'
  final String lifestyle; // 'non_smoker' | 'non_drinker' | 'any'
  final String genderPref; // 'male_only' | 'female_only' | 'any'

  const RoommateHabits({
    this.sleep = 'flexible',
    this.cleanliness = 'moderate',
    this.studyNoise = 'flexible',
    this.visitors = 'weekends_only',
    this.cooking = 'cook_separate',
    this.lifestyle = 'non_smoker',
    this.genderPref = 'any',
  });

  factory RoommateHabits.fromJson(Map<String, dynamic> json) {
    return RoommateHabits(
      sleep: json['sleep'] as String? ?? 'flexible',
      cleanliness: json['cleanliness'] as String? ?? 'moderate',
      studyNoise: json['study_noise'] as String? ?? 'flexible',
      visitors: json['visitors'] as String? ?? 'weekends_only',
      cooking: json['cooking'] as String? ?? 'cook_separate',
      lifestyle: json['lifestyle'] as String? ?? 'non_smoker',
      genderPref: json['gender_pref'] as String? ?? 'any',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'sleep': sleep,
      'cleanliness': cleanliness,
      'study_noise': studyNoise,
      'visitors': visitors,
      'cooking': cooking,
      'lifestyle': lifestyle,
      'gender_pref': genderPref,
    };
  }

  String get sleepLabel {
    switch (sleep) {
      case 'early_bird':
        return '🌅 Early Bird (sleeps early)';
      case 'night_owl':
        return '🌙 Night Owl (stays up late)';
      default:
        return '⏰ Flexible Hours';
    }
  }

  String get cleanlinessLabel {
    switch (cleanliness) {
      case 'neat':
        return '🧼 Ultra Neat & Tidy';
      case 'moderate':
        return '✨ Moderately Clean';
      default:
        return '🛋️ Relaxed';
    }
  }

  String get studyLabel {
    switch (studyNoise) {
      case 'silent':
        return '🤫 Needs Pin-Drop Silence';
      case 'music_ok':
        return '🎧 Music / Group Study OK';
      default:
        return '📖 Flexible Study Mode';
    }
  }

  String get visitorsLabel {
    switch (visitors) {
      case 'no_overnight':
        return '🚫 No Overnight Guests';
      case 'weekends_only':
        return '👥 Guests on Weekends Only';
      default:
        return '🎉 Visitors Welcome';
    }
  }

  String get cookingLabel {
    switch (cooking) {
      case 'cook_together':
        return '🍲 Cook Together & Split Costs';
      case 'cook_separate':
        return '🍳 Cook Separately';
      default:
        return '🥡 Takeouts & Eateries';
    }
  }
}

class RoommateRequest {
  final String id;
  final String userId;
  final String campusId;
  final String userName;
  final String? userAvatar;
  final String? gender;
  final String? faculty;
  final String? department;
  final String? level;
  final bool hasRoom; // true = has room to share, false = looking for room & partner
  final String roomType; // 'Single Room', 'Self-Contain', '2-Bedroom Flat', 'Apartment'
  final String preferredLocation;
  final int budgetMax;
  final int rentSplit;
  final String moveInTimeline; // 'Immediate', 'Within 1 Month', 'Next Semester', 'Flexible'
  final RoommateHabits habits;
  final String bioNote;
  final List<String> photos;
  final bool isVerified;
  final String status; // 'active', 'matched', 'closed'
  final DateTime createdAt;

  RoommateRequest({
    required this.id,
    required this.userId,
    this.campusId = 'fulafia',
    required this.userName,
    this.userAvatar,
    this.gender,
    this.faculty,
    this.department,
    this.level,
    required this.hasRoom,
    this.roomType = 'Self-Contain',
    required this.preferredLocation,
    required this.budgetMax,
    required this.rentSplit,
    this.moveInTimeline = 'Flexible',
    required this.habits,
    required this.bioNote,
    this.photos = const [],
    this.isVerified = false,
    this.status = 'active',
    required this.createdAt,
  });

  factory RoommateRequest.fromJson(Map<String, dynamic> json) {
    final habitsData = json['habits'] is Map<String, dynamic>
        ? json['habits'] as Map<String, dynamic>
        : <String, dynamic>{};

    final rawPhotos = json['photos'];
    List<String> parsedPhotos = [];
    if (rawPhotos is List) {
      parsedPhotos = rawPhotos.map((e) => e.toString()).toList();
    }

    return RoommateRequest(
      id: json['id'] as String? ?? '',
      userId: json['user_id'] as String? ?? '',
      campusId: json['campus_id'] as String? ?? 'fulafia',
      userName: json['user_name'] as String? ?? 'Campus Student',
      userAvatar: json['user_avatar'] as String?,
      gender: json['gender'] as String?,
      faculty: json['faculty'] as String?,
      department: json['department'] as String?,
      level: json['level'] as String?,
      hasRoom: json['has_room'] as bool? ?? false,
      roomType: json['room_type'] as String? ?? 'Self-Contain',
      preferredLocation: json['preferred_location'] as String? ?? 'Campus Area',
      budgetMax: (json['budget_max'] as num?)?.toInt() ?? 0,
      rentSplit: (json['rent_split'] as num?)?.toInt() ?? 0,
      moveInTimeline: json['move_in_timeline'] as String? ?? 'Flexible',
      habits: RoommateHabits.fromJson(habitsData),
      bioNote: json['bio_note'] as String? ?? '',
      photos: parsedPhotos,
      isVerified: json['is_verified'] as bool? ?? false,
      status: json['status'] as String? ?? 'active',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'campus_id': campusId,
      'user_name': userName,
      'user_avatar': userAvatar,
      'gender': gender,
      'faculty': faculty,
      'department': department,
      'level': level,
      'has_room': hasRoom,
      'room_type': roomType,
      'preferred_location': preferredLocation,
      'budget_max': budgetMax,
      'rent_split': rentSplit,
      'move_in_timeline': moveInTimeline,
      'habits': habits.toJson(),
      'bio_note': bioNote,
      'photos': photos,
      'is_verified': isVerified,
      'status': status,
      'created_at': createdAt.toIso8601String(),
    };
  }

  RoommateRequest copyWith({
    String? id,
    String? userId,
    String? campusId,
    String? userName,
    String? userAvatar,
    String? gender,
    String? faculty,
    String? department,
    String? level,
    bool? hasRoom,
    String? roomType,
    String? preferredLocation,
    int? budgetMax,
    int? rentSplit,
    String? moveInTimeline,
    RoommateHabits? habits,
    String? bioNote,
    List<String>? photos,
    bool? isVerified,
    String? status,
    DateTime? createdAt,
  }) {
    return RoommateRequest(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      campusId: campusId ?? this.campusId,
      userName: userName ?? this.userName,
      userAvatar: userAvatar ?? this.userAvatar,
      gender: gender ?? this.gender,
      faculty: faculty ?? this.faculty,
      department: department ?? this.department,
      level: level ?? this.level,
      hasRoom: hasRoom ?? this.hasRoom,
      roomType: roomType ?? this.roomType,
      preferredLocation: preferredLocation ?? this.preferredLocation,
      budgetMax: budgetMax ?? this.budgetMax,
      rentSplit: rentSplit ?? this.rentSplit,
      moveInTimeline: moveInTimeline ?? this.moveInTimeline,
      habits: habits ?? this.habits,
      bioNote: bioNote ?? this.bioNote,
      photos: photos ?? this.photos,
      isVerified: isVerified ?? this.isVerified,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

class RoommateHandshake {
  final String id;
  final String requestId;
  final String senderId;
  final String receiverId;
  final String status; // 'pending', 'accepted', 'declined', 'cancelled'
  final String? introNote;
  final int compatibilityScore;
  final List<String> sharedHighlights;
  final String? chatThreadId;
  final DateTime createdAt;
  final DateTime? acceptedAt;
  final String? senderName;
  final String? senderAvatar;
  final String? senderPhone;
  final String? receiverName;
  final String? receiverAvatar;
  final String? receiverPhone;
  final RoommateRequest? request;

  const RoommateHandshake({
    required this.id,
    required this.requestId,
    required this.senderId,
    required this.receiverId,
    this.status = 'pending',
    this.introNote,
    this.compatibilityScore = 50,
    this.sharedHighlights = const [],
    this.chatThreadId,
    required this.createdAt,
    this.acceptedAt,
    this.senderName,
    this.senderAvatar,
    this.senderPhone,
    this.receiverName,
    this.receiverAvatar,
    this.receiverPhone,
    this.request,
  });

  bool get isAccepted => status == 'accepted';
  bool get isPending => status == 'pending';

  factory RoommateHandshake.fromJson(Map<String, dynamic> json) {
    return RoommateHandshake(
      id: json['id'] as String? ?? '',
      requestId: json['request_id'] as String? ?? '',
      senderId: json['sender_id'] as String? ?? '',
      receiverId: json['receiver_id'] as String? ?? '',
      status: json['status'] as String? ?? 'pending',
      introNote: json['intro_note'] as String?,
      compatibilityScore: (json['compatibility_score'] as num?)?.toInt() ?? 50,
      sharedHighlights: json['shared_highlights'] is List
          ? (json['shared_highlights'] as List).map((e) => e.toString()).toList()
          : [],
      chatThreadId: json['chat_thread_id'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      acceptedAt: json['accepted_at'] != null
          ? DateTime.tryParse(json['accepted_at'].toString())
          : null,
      senderName: json['sender_name'] as String?,
      senderAvatar: json['sender_avatar'] as String?,
      senderPhone: json['sender_phone'] as String?,
      receiverName: json['receiver_name'] as String?,
      receiverAvatar: json['receiver_avatar'] as String?,
      receiverPhone: json['receiver_phone'] as String?,
      request: json['request'] != null
          ? RoommateRequest.fromJson(json['request'] as Map<String, dynamic>)
          : null,
    );
  }
}
