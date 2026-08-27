class HousingListing {
  final String id;
  final String ownerId;
  final String title;
  final String? description;
  final String category;
  final int rentAmount;
  final String rentPeriod;
  final String? address;
  final double? latitude;
  final double? longitude;
  final List<String> amenities;
  final String? houseRules;
  final bool noSuddenIncrement;
  final DateTime? availabilityDate;
  final List<String> photos;
  final String? videoUrl;
  final String status;
  final bool isVerified;
  final DateTime createdAt;
  final DateTime updatedAt;

  HousingListing({
    required this.id,
    required this.ownerId,
    required this.title,
    this.description,
    required this.category,
    required this.rentAmount,
    this.rentPeriod = 'yearly',
    this.address,
    this.latitude,
    this.longitude,
    this.amenities = const [],
    this.houseRules,
    this.noSuddenIncrement = false,
    this.availabilityDate,
    this.photos = const [],
    this.videoUrl,
    this.status = 'active',
    this.isVerified = false,
    required this.createdAt,
    required this.updatedAt,
  });

  factory HousingListing.fromJson(Map<String, dynamic> json) {
    return HousingListing(
      id: json['id'] as String,
      ownerId: json['owner_id'] as String,
      title: json['title'] as String,
      description: json['description'] as String?,
      category: json['category'] as String,
      rentAmount: json['rent_amount'] as int,
      rentPeriod: json['rent_period'] as String? ?? 'yearly',
      address: json['address'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      amenities:
          (json['amenities'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      houseRules: json['house_rules'] as String?,
      noSuddenIncrement: json['no_sudden_increment'] as bool? ?? false,
      availabilityDate: json['availability_date'] != null
          ? DateTime.parse(json['availability_date'] as String)
          : null,
      photos:
          (json['photos'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      videoUrl: json['video_url'] as String?,
      status: json['status'] as String? ?? 'active',
      isVerified: json['is_verified'] as bool? ?? false,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: json['updated_at'] != null ? DateTime.parse(json['updated_at'] as String) : DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'owner_id': ownerId,
      'title': title,
      if (description != null) 'description': description,
      'category': category,
      'rent_amount': rentAmount,
      'rent_period': rentPeriod,
      if (address != null) 'address': address,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      'amenities': amenities,
      if (houseRules != null) 'house_rules': houseRules,
      'no_sudden_increment': noSuddenIncrement,
      if (availabilityDate != null)
        'availability_date': availabilityDate?.toIso8601String(),
      'photos': photos,
      if (videoUrl != null) 'video_url': videoUrl,
      'status': status,
      'is_verified': isVerified,
    };
  }
}
