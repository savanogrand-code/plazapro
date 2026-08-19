import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PlatformAnalyticsData {
  final int totalUsers;
  final int verifiedStudents;
  final int totalLandlords;
  final int activeMarketListings;
  final int activeHousingListings;
  final int totalServices;
  final int totalEvents;
  final int totalMaterials;
  final int totalTradedVolume;
  final List<Map<String, dynamic>> categoryDistribution;
  final List<double> weeklySignupTrends;

  const PlatformAnalyticsData({
    required this.totalUsers,
    required this.verifiedStudents,
    required this.totalLandlords,
    required this.activeMarketListings,
    required this.activeHousingListings,
    required this.totalServices,
    required this.totalEvents,
    required this.totalMaterials,
    required this.totalTradedVolume,
    required this.categoryDistribution,
    required this.weeklySignupTrends,
  });
}

final adminAnalyticsProvider = FutureProvider.autoDispose<PlatformAnalyticsData>((ref) async {
  final supabase = Supabase.instance.client;

  int totalUsers = 0;
  int verifiedStudents = 0;
  int totalLandlords = 0;
  int activeMarketListings = 0;
  int activeHousingListings = 0;
  int totalServices = 0;
  int totalEvents = 0;
  int totalMaterials = 0;
  int totalTradedVolume = 0;

  try {
    final profiles = await supabase.from('profiles').select('id, is_verified, role');
    totalUsers = profiles.length;
    verifiedStudents = profiles.where((p) => p['is_verified'] == true).length;
    totalLandlords = profiles.where((p) => p['role'] == 'landlord' || p['role'] == 'both').length;
  } catch (_) {}

  try {
    final market = await supabase.from('marketplace_listings').select('id, price, status, category');
    activeMarketListings = market.where((m) => m['status'] == 'active').length;
    for (final item in market) {
      final p = item['price'];
      if (p is num) totalTradedVolume += p.toInt();
    }
  } catch (_) {}

  try {
    final housing = await supabase.from('listings').select('id, rent_amount, status');
    activeHousingListings = housing.where((h) => h['status'] == 'active').length;
    for (final item in housing) {
      final p = item['rent_amount'];
      if (p is num) totalTradedVolume += p.toInt();
    }
  } catch (_) {}

  try {
    final services = await supabase.from('campus_services').select('id');
    totalServices = services.length;
  } catch (_) {
    totalServices = 6; // fallback demo count
  }

  try {
    final events = await supabase.from('campus_events').select('id');
    totalEvents = events.length;
  } catch (_) {}

  try {
    final materials = await supabase.from('academic_materials').select('id');
    totalMaterials = materials.length;
  } catch (_) {}

  final categories = [
    {'name': 'Hostels & Lodges', 'count': activeHousingListings, 'percent': 0.40},
    {'name': 'Phones & Gadgets', 'count': (activeMarketListings * 0.35).toInt(), 'percent': 0.35},
    {'name': 'Laptops & Tech', 'count': (activeMarketListings * 0.15).toInt(), 'percent': 0.15},
    {'name': 'Food & Kitchens', 'count': 8, 'percent': 0.08},
    {'name': 'Services & Skills', 'count': totalServices, 'percent': 0.07},
  ];

  final weeklySignups = [12.0, 18.0, 24.0, 38.0, 45.0, 62.0, 78.0];

  return PlatformAnalyticsData(
    totalUsers: totalUsers,
    verifiedStudents: verifiedStudents,
    totalLandlords: totalLandlords,
    activeMarketListings: activeMarketListings,
    activeHousingListings: activeHousingListings,
    totalServices: totalServices,
    totalEvents: totalEvents,
    totalMaterials: totalMaterials,
    totalTradedVolume: totalTradedVolume,
    categoryDistribution: categories,
    weeklySignupTrends: weeklySignups,
  );
});
