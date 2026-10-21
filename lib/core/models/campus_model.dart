class CampusModel {
  final String id;
  final String name;
  final String shortName;
  final String city;
  final String state;
  final double latitude;
  final double longitude;
  final String? emailDomain;
  final String? logoUrl;
  final bool isActive;
  final List<String> meetupSpots;
  final DateTime? createdAt;

  const CampusModel({
    required this.id,
    required this.name,
    required this.shortName,
    required this.city,
    required this.state,
    required this.latitude,
    required this.longitude,
    this.emailDomain,
    this.logoUrl,
    this.isActive = true,
    this.meetupSpots = const [],
    this.createdAt,
  });

  factory CampusModel.fromJson(Map<String, dynamic> json) {
    List<String> parsedSpots = [];
    if (json['meetup_spots'] != null) {
      if (json['meetup_spots'] is List) {
        parsedSpots = (json['meetup_spots'] as List).map((e) => e.toString()).toList();
      }
    }

    return CampusModel(
      id: json['id'] as String? ?? 'fulafia',
      name: json['name'] as String? ?? 'Federal University of Lafia',
      shortName: json['short_name'] as String? ?? 'FULAFIA',
      city: json['city'] as String? ?? 'Lafia',
      state: json['state'] as String? ?? 'Nasarawa State',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 8.5060,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 8.5227,
      emailDomain: json['email_domain'] as String?,
      logoUrl: json['logo_url'] as String?,
      isActive: json['is_active'] as bool? ?? true,
      meetupSpots: parsedSpots,
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'short_name': shortName,
      'city': city,
      'state': state,
      'latitude': latitude,
      'longitude': longitude,
      'email_domain': emailDomain,
      'logo_url': logoUrl,
      'is_active': isActive,
      'meetup_spots': meetupSpots,
      'created_at': createdAt?.toIso8601String(),
    };
  }

  CampusModel copyWith({
    String? id,
    String? name,
    String? shortName,
    String? city,
    String? state,
    double? latitude,
    double? longitude,
    String? emailDomain,
    String? logoUrl,
    bool? isActive,
    List<String>? meetupSpots,
    DateTime? createdAt,
  }) {
    return CampusModel(
      id: id ?? this.id,
      name: name ?? this.name,
      shortName: shortName ?? this.shortName,
      city: city ?? this.city,
      state: state ?? this.state,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      emailDomain: emailDomain ?? this.emailDomain,
      logoUrl: logoUrl ?? this.logoUrl,
      isActive: isActive ?? this.isActive,
      meetupSpots: meetupSpots ?? this.meetupSpots,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  // Built-in Default Campus (FULAFIA Launch Campus)
  static const CampusModel fulafia = CampusModel(
    id: 'fulafia',
    name: 'Federal University of Lafia',
    shortName: 'FULAFIA',
    city: 'Lafia',
    state: 'Nasarawa State',
    latitude: 8.5060,
    longitude: 8.5227,
    emailDomain: 'fulafia.edu.ng',
    isActive: true,
    meetupSpots: [
      'Main Library Gate',
      'Senate Building',
      'Main Campus Gate',
      'Faculty of Science Complex',
    ],
  );

  static const CampusModel unilag = CampusModel(
    id: 'unilag',
    name: 'University of Lagos',
    shortName: 'UNILAG',
    city: 'Akoka',
    state: 'Lagos State',
    latitude: 6.5173,
    longitude: 3.3869,
    emailDomain: 'unilag.edu.ng',
    isActive: true,
    meetupSpots: [
      'Senate Building',
      'Main Gate',
      'CITS',
      'UNILAG Lagoon Front',
      'New Hall',
    ],
  );

  static const CampusModel uniben = CampusModel(
    id: 'uniben',
    name: 'University of Benin',
    shortName: 'UNIBEN',
    city: 'Benin City',
    state: 'Edo State',
    latitude: 6.3995,
    longitude: 5.6145,
    emailDomain: 'uniben.edu',
    isActive: true,
    meetupSpots: [
      'Ugbowo Main Gate',
      'Hall 2 Car Park',
      'Basement',
      'June 12 Building',
    ],
  );

  static const CampusModel abu = CampusModel(
    id: 'abu',
    name: 'Ahmadu Bello University',
    shortName: 'ABU',
    city: 'Zaria',
    state: 'Kaduna State',
    latitude: 11.1524,
    longitude: 7.6496,
    emailDomain: 'abu.edu.ng',
    isActive: true,
    meetupSpots: [
      'Senate Building',
      'Convocation Square',
      'Main Gate',
      'ICSA Hall',
    ],
  );

  static const CampusModel ui = CampusModel(
    id: 'ui',
    name: 'University of Ibadan',
    shortName: 'UI',
    city: 'Ibadan',
    state: 'Oyo State',
    latitude: 7.4443,
    longitude: 3.8996,
    emailDomain: 'ui.edu.ng',
    isActive: true,
    meetupSpots: [
      'Trenchard Hall',
      'Student Union Building',
      'Main Gate',
      'Kenneth Dike Library',
    ],
  );

  static const CampusModel unn = CampusModel(
    id: 'unn',
    name: 'University of Nigeria',
    shortName: 'UNN',
    city: 'Nsukka',
    state: 'Enugu State',
    latitude: 6.8645,
    longitude: 7.4083,
    emailDomain: 'unn.edu.ng',
    isActive: true,
    meetupSpots: [
      'Freedom Square',
      'Nnamdi Azikiwe Library',
      'CEC',
      'Main Gate',
    ],
  );

  static const CampusModel oau = CampusModel(
    id: 'oau',
    name: 'Obafemi Awolowo University',
    shortName: 'OAU',
    city: 'Ile-Ife',
    state: 'Osun State',
    latitude: 7.5192,
    longitude: 4.5230,
    emailDomain: 'oauife.edu.ng',
    isActive: true,
    meetupSpots: [
      'Spider Building',
      'Amphitheatre',
      'Oduduwa Hall',
      'SUB Car Park',
    ],
  );

  static const CampusModel futa = CampusModel(
    id: 'futa',
    name: 'Federal University of Technology, Akure',
    shortName: 'FUTA',
    city: 'Akure',
    state: 'Ondo State',
    latitude: 7.3034,
    longitude: 5.1388,
    emailDomain: 'futa.edu.ng',
    isActive: true,
    meetupSpots: [
      'Obanla Gate',
      'South Gate',
      'Hilltop Auditorium',
    ],
  );

  static const List<CampusModel> defaultCampuses = [
    fulafia,
    unilag,
    uniben,
    abu,
    ui,
    unn,
    oau,
    futa,
  ];
}
