class MarketplaceListing {
  final String id;
  final String sellerId;
  final String campusId;
  final String title;
  final String? description;
  final int price;
  final String condition; // new, like_new, used
  final String category; // phones, laptops, textbooks, furniture
  final List<String> photos;
  final String? videoUrl;
  final String? locationText;
  final double? latitude;
  final double? longitude;
  final String status;
  final bool isFeatured;
  final DateTime? featuredUntil;
  final DateTime? bumpedAt;
  final DateTime createdAt;
  final DateTime? updatedAt;

  MarketplaceListing({
    required this.id,
    required this.sellerId,
    this.campusId = 'fulafia',
    required this.title,
    this.description,
    required this.price,
    required this.condition,
    required this.category,
    this.photos = const [],
    this.videoUrl,
    this.locationText,
    this.latitude,
    this.longitude,
    this.status = 'active',
    this.isFeatured = false,
    this.featuredUntil,
    this.bumpedAt,
    required this.createdAt,
    this.updatedAt,
  });

  factory MarketplaceListing.fromJson(Map<String, dynamic> json) {
    return MarketplaceListing(
      id: json['id'] as String,
      sellerId: json['seller_id'] as String,
      campusId: json['campus_id'] as String? ?? 'fulafia',
      title: json['title'] as String,
      description: json['description'] as String?,
      price: json['price'] as int,
      condition: json['condition'] as String,
      category: json['category'] as String,
      photos:
          (json['photos'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      videoUrl: json['video_url'] as String?,
      locationText: json['location_text'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      status: json['status'] as String? ?? 'active',
      isFeatured: json['is_featured'] as bool? ?? false,
      featuredUntil: json['featured_until'] != null ? DateTime.tryParse(json['featured_until'].toString()) : null,
      bumpedAt: json['bumped_at'] != null ? DateTime.tryParse(json['bumped_at'].toString()) : null,
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now() : DateTime.now(),
      updatedAt: json['updated_at'] != null ? DateTime.tryParse(json['updated_at'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'seller_id': sellerId,
      'campus_id': campusId,
      'title': title,
      if (description != null) 'description': description,
      'price': price,
      'condition': condition,
      'category': category,
      'photos': photos,
      if (videoUrl != null) 'video_url': videoUrl,
      if (locationText != null) 'location_text': locationText,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      'status': status,
      'is_featured': isFeatured,
      if (featuredUntil != null) 'featured_until': featuredUntil?.toIso8601String(),
      if (bumpedAt != null) 'bumped_at': bumpedAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt?.toIso8601String(),
    };
  }
}
