import 'package:flutter/material.dart';

enum ServiceCategory {
  barbering('Barbering & Haircuts', Icons.content_cut_rounded, 'barbering'),
  braiding('Braids, Wigs & Hair', Icons.face_3_rounded, 'braiding'),
  phoneRepairs('Phone & Laptop Repair', Icons.phonelink_setup_rounded, 'phoneRepairs'),
  graphicDesign('Graphic Design & Print', Icons.palette_outlined, 'graphicDesign'),
  photography('Photography & Video', Icons.camera_alt_outlined, 'photography'),
  baking('Cakes & Pastries', Icons.cake_outlined, 'baking'),
  tailoring('Tailoring & Alterations', Icons.checkroom_rounded, 'tailoring'),
  makeup('Makeup & Aesthetics', Icons.brush_outlined, 'makeup'),
  tutoring('Academic Tutoring & Tech', Icons.school_outlined, 'tutoring');

  final String displayName;
  final IconData icon;
  final String code;

  const ServiceCategory(this.displayName, this.icon, this.code);

  static ServiceCategory fromString(String val) {
    return ServiceCategory.values.firstWhere(
      (e) => e.code.toLowerCase() == val.toLowerCase() || e.name.toLowerCase() == val.toLowerCase(),
      orElse: () => ServiceCategory.barbering,
    );
  }
}

class ServicePackageTier {
  final String title;
  final int price;
  final String description;

  const ServicePackageTier({
    required this.title,
    required this.price,
    required this.description,
  });

  factory ServicePackageTier.fromJson(Map<String, dynamic> json) {
    return ServicePackageTier(
      title: json['title'] as String? ?? 'Standard Package',
      price: (json['price'] as num?)?.toInt() ?? 1000,
      description: json['description'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'price': price,
        'description': description,
      };
}

class CampusService {
  final String id;
  final String providerId;
  final String providerName;
  final String? providerAvatar;
  final bool isProviderVerified;
  final String? faculty;
  final String? department;
  final String title;
  final String description;
  final ServiceCategory category;
  final int startingPrice;
  final List<ServicePackageTier> packages;
  final String location;
  final String deliveryType; // 'hostel_visit', 'walk_in', 'remote'
  final List<String> portfolioPhotos;
  final String phone;
  final String whatsapp;
  final double rating;
  final int reviewCount;
  final String status; // 'active', 'busy', 'paused'
  final String campusId;
  final DateTime createdAt;

  const CampusService({
    required this.id,
    required this.providerId,
    required this.providerName,
    this.providerAvatar,
    this.isProviderVerified = true,
    this.faculty,
    this.department,
    required this.title,
    required this.description,
    required this.category,
    required this.startingPrice,
    this.packages = const [],
    required this.location,
    this.deliveryType = 'hostel_visit',
    this.portfolioPhotos = const [],
    required this.phone,
    required this.whatsapp,
    this.rating = 5.0,
    this.reviewCount = 0,
    this.status = 'active',
    this.campusId = 'fulafia',
    required this.createdAt,
  });

  String get deliveryTypeLabel {
    switch (deliveryType) {
      case 'hostel_visit':
        return 'Hostel Visit';
      case 'walk_in':
        return 'Walk-In';
      case 'remote':
        return 'Online / Remote';
      default:
        return 'Campus Wide';
    }
  }

  factory CampusService.fromJson(Map<String, dynamic> json) {
    return CampusService(
      id: json['id'] as String,
      providerId: json['provider_id'] as String? ?? 'provider-unknown',
      providerName: json['provider_name'] as String? ?? 'Campus Specialist',
      providerAvatar: json['provider_avatar'] as String?,
      isProviderVerified: json['is_provider_verified'] as bool? ?? true,
      faculty: json['faculty'] as String?,
      department: json['department'] as String?,
      title: json['title'] as String? ?? 'Student Service',
      description: json['description'] as String? ?? '',
      category: ServiceCategory.fromString(json['category'] as String? ?? 'barbering'),
      startingPrice: (json['starting_price'] as num?)?.toInt() ?? 1500,
      packages: (json['packages'] as List<dynamic>?)
              ?.map((e) => ServicePackageTier.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      location: json['location'] as String? ?? 'Campus Environs',
      deliveryType: json['delivery_type'] as String? ?? 'hostel_visit',
      portfolioPhotos: (json['portfolio_photos'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      phone: json['phone'] as String? ?? '08000000000',
      whatsapp: json['whatsapp'] as String? ?? '2348000000000',
      rating: (json['rating'] as num?)?.toDouble() ?? 5.0,
      reviewCount: (json['review_count'] as num?)?.toInt() ?? 0,
      status: json['status'] as String? ?? 'active',
      campusId: json['campus_id'] as String? ?? 'fulafia',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'provider_id': providerId,
        'provider_name': providerName,
        'provider_avatar': providerAvatar,
        'is_provider_verified': isProviderVerified,
        'faculty': faculty,
        'department': department,
        'title': title,
        'description': description,
        'category': category.name,
        'starting_price': startingPrice,
        'packages': packages.map((e) => e.toJson()).toList(),
        'location': location,
        'delivery_type': deliveryType,
        'portfolio_photos': portfolioPhotos,
        'phone': phone,
        'whatsapp': whatsapp,
        'rating': rating,
        'review_count': reviewCount,
        'status': status,
        'campus_id': campusId,
        'created_at': createdAt.toIso8601String(),
      };
}
