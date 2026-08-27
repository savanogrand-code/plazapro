class MarketplaceListing {
  final String id;
  final String sellerId;
  final String title;
  final String? description;
  final int price;
  final String condition; // new, like_new, used
  final String category; // phones, laptops, textbooks, furniture
  final List<String> photos;
  final String? locationText;
  final double? latitude;
  final double? longitude;
  final String status;
  final DateTime createdAt;
  final DateTime? updatedAt;

  MarketplaceListing({
    required this.id,
    required this.sellerId,
    required this.title,
    this.description,
    required this.price,
    required this.condition,
    required this.category,
    this.photos = const [],
    this.locationText,
    this.latitude,
    this.longitude,
    this.status = 'active',
    required this.createdAt,
    this.updatedAt,
  });

  factory MarketplaceListing.fromJson(Map<String, dynamic> json) {
    return MarketplaceListing(
      id: json['id'] as String,
      sellerId: json['seller_id'] as String,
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
      locationText: json['location_text'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      status: json['status'] as String? ?? 'active',
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: json['updated_at'] != null ? DateTime.parse(json['updated_at'] as String) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'seller_id': sellerId,
      'title': title,
      if (description != null) 'description': description,
      'price': price,
      'condition': condition,
      'category': category,
      'photos': photos,
      if (locationText != null) 'location_text': locationText,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      'status': status,
    };
  }
}
