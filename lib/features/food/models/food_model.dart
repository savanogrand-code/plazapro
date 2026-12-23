enum FoodCategory {
  rice, // Rice & Pastas 🍚
  soups, // Soups & Swallows 🍲
  grills, // Shawarma & Grills 🍗
  bakes, // Pastries & Cakes 🎂
  drinks, // Drinks & Parfaits 🧃
  other,
}

extension FoodCategoryX on FoodCategory {
  String get displayName {
    switch (this) {
      case FoodCategory.rice:
        return 'Rice & Pasta';
      case FoodCategory.soups:
        return 'Soups & Swallows';
      case FoodCategory.grills:
        return 'Grills & Shawarma';
      case FoodCategory.bakes:
        return 'Pastries & Bakery';
      case FoodCategory.drinks:
        return 'Drinks & Parfaits';
      case FoodCategory.other:
        return 'Snacks & Bites';
    }
  }

  static FoodCategory fromString(String val) {
    switch (val.toLowerCase()) {
      case 'rice':
        return FoodCategory.rice;
      case 'soups':
        return FoodCategory.soups;
      case 'grills':
      case 'shawarma':
        return FoodCategory.grills;
      case 'bakes':
      case 'pastries':
        return FoodCategory.bakes;
      case 'drinks':
        return FoodCategory.drinks;
      default:
        return FoodCategory.other;
    }
  }
}

class FoodExtraOption {
  final String name;
  final int price;

  const FoodExtraOption({required this.name, required this.price});

  factory FoodExtraOption.fromJson(Map<String, dynamic> json) {
    return FoodExtraOption(
      name: json['name'] as String? ?? '',
      price: (json['price'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {'name': name, 'price': price};
}

class KitchenChef {
  final String id;
  final String name;
  final String lodgeName;
  final String avatarUrl;
  final String phoneNumber;
  final String whatsappNumber;
  final double rating;
  final int reviewsCount;
  final String deliveryTime; // e.g. "20-30 mins"
  final int deliveryFee; // e.g. 300
  final bool isOpenNow;
  final String specialty;
  final String bio;

  /// active once an admin approved it
  final String status;

  KitchenChef({
    required this.id,
    required this.name,
    required this.lodgeName,
    required this.avatarUrl,
    required this.phoneNumber,
    required this.whatsappNumber,
    this.rating = 0.0,
    this.reviewsCount = 0,
    this.deliveryTime = '20-30 mins',
    this.deliveryFee = 300,
    this.isOpenNow = true,
    required this.specialty,
    required this.bio,
    this.status = 'active',
  });

  factory KitchenChef.fromJson(Map<String, dynamic> json) {
    return KitchenChef(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Campus Chef',
      lodgeName: json['lodge_name'] as String? ?? 'Campus Gate Lodge',
      avatarUrl: json['avatar_url'] as String? ??
          'https://images.unsplash.com/photo-1577219491135-ce391730fb2c?w=400&q=80',
      phoneNumber: json['phone_number'] as String? ?? '',
      whatsappNumber: json['whatsapp_number'] as String? ?? '',
      rating: (json['rating'] as num?)?.toDouble() ?? 0.0,
      reviewsCount: (json['reviews_count'] as num?)?.toInt() ?? 0,
      deliveryTime: json['delivery_time'] as String? ?? '25 mins',
      deliveryFee: (json['delivery_fee'] as num?)?.toInt() ?? 300,
      isOpenNow: json['is_open_now'] as bool? ?? true,
      specialty: json['specialty'] as String? ?? 'Jollof & Grills',
      bio: json['bio'] as String? ?? '',
      status: json['status'] as String? ?? 'active',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'lodge_name': lodgeName,
      'avatar_url': avatarUrl,
      'phone_number': phoneNumber,
      'whatsapp_number': whatsappNumber,
      'rating': rating,
      'reviews_count': reviewsCount,
      'delivery_time': deliveryTime,
      'delivery_fee': deliveryFee,
      'is_open_now': isOpenNow,
      'specialty': specialty,
      'bio': bio,
    };
  }
}

class FoodItem {
  final String id;
  final String kitchenId;
  final String kitchenName;
  final String lodgeLocation;
  final String name;
  final String description;
  final int price;
  final String photoUrl;
  final FoodCategory category;
  final bool isAvailable;
  final String prepTime;
  final List<FoodExtraOption> extraOptions;

  FoodItem({
    required this.id,
    required this.kitchenId,
    required this.kitchenName,
    required this.lodgeLocation,
    required this.name,
    required this.description,
    required this.price,
    required this.photoUrl,
    required this.category,
    this.isAvailable = true,
    this.prepTime = '20 mins',
    this.extraOptions = const [],
  });

  factory FoodItem.fromJson(Map<String, dynamic> json) {
    var extrasList = <FoodExtraOption>[];
    if (json['extra_options'] != null) {
      extrasList = (json['extra_options'] as List<dynamic>)
          .map((e) => FoodExtraOption.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    return FoodItem(
      id: json['id'] as String? ?? '',
      kitchenId: json['kitchen_id'] as String? ?? '',
      kitchenName: json['kitchen_name'] as String? ?? 'Lodge Kitchen',
      lodgeLocation: json['lodge_location'] as String? ?? 'Precious Lodge',
      name: json['name'] as String? ?? 'Delicious Meal',
      description: json['description'] as String? ?? '',
      price: (json['price'] as num?)?.toInt() ?? 1500,
      photoUrl: json['photo_url'] as String? ??
          'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?w=800&q=80',
      category: FoodCategoryX.fromString(json['category'] as String? ?? 'rice'),
      isAvailable: json['is_available'] as bool? ?? true,
      prepTime: json['prep_time'] as String? ?? '20 mins',
      extraOptions: extrasList,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'kitchen_id': kitchenId,
      'kitchen_name': kitchenName,
      'lodge_location': lodgeLocation,
      'name': name,
      'description': description,
      'price': price,
      'photo_url': photoUrl,
      'category': category.name,
      'is_available': isAvailable,
      'prep_time': prepTime,
      'extra_options': extraOptions.map((e) => e.toJson()).toList(),
    };
  }
}

class FoodCartItem {
  final String? id;
  final FoodItem item;
  final int quantity;
  final List<FoodExtraOption> selectedExtras;
  final String specialInstructions;

  const FoodCartItem({
    this.id,
    required this.item,
    this.quantity = 1,
    this.selectedExtras = const [],
    this.specialInstructions = '',
  });

  String get cartId =>
      id ??
      '${item.id}_${selectedExtras.map((e) => "${e.name}:${e.price}").join("_")}_$specialInstructions';

  int get totalPerItem {
    final extrasSum = selectedExtras.fold<int>(0, (sum, e) => sum + e.price);
    return (item.price + extrasSum) * quantity;
  }

  FoodCartItem copyWith({
    String? id,
    FoodItem? item,
    int? quantity,
    List<FoodExtraOption>? selectedExtras,
    String? specialInstructions,
  }) {
    return FoodCartItem(
      id: id ?? this.id,
      item: item ?? this.item,
      quantity: quantity ?? this.quantity,
      selectedExtras: selectedExtras ?? this.selectedExtras,
      specialInstructions: specialInstructions ?? this.specialInstructions,
    );
  }
}
