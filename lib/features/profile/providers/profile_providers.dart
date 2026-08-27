import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../housing/models/housing_listing.dart';
import '../../marketplace/models/marketplace_listing.dart';

final myActiveHousingProvider = FutureProvider.autoDispose.family<List<HousingListing>, String>((ref, userId) async {
  final res = await Supabase.instance.client
      .from('listings')
      .select()
      .eq('owner_id', userId)
      .order('created_at', ascending: false);
  return (res as List).map((e) => HousingListing.fromJson(e)).toList();
});

final myActiveMarketplaceProvider = FutureProvider.autoDispose.family<List<MarketplaceListing>, String>((ref, userId) async {
  final res = await Supabase.instance.client
      .from('marketplace_listings')
      .select()
      .eq('seller_id', userId)
      .order('created_at', ascending: false);
  return (res as List).map((e) => MarketplaceListing.fromJson(e)).toList();
});

final userStatsProvider = FutureProvider.autoDispose.family<Map<String, int>, String>((ref, userId) async {
  final supabase = Supabase.instance.client;

  // TODO: Replace with Supabase RPC SUM() function for production scale
  final housingRes = await supabase.from('listings').select('id, status, rent_amount').eq('owner_id', userId);
  final marketplaceRes = await supabase.from('marketplace_listings').select('id, status, price').eq('seller_id', userId);

  int soldCount = 0;
  int totalRevenue = 0;

  for (var h in housingRes) {
    if (h['status'] == 'rented') {
      soldCount++;
      totalRevenue += (h['rent_amount'] as int? ?? 0);
    }
  }
  for (var m in marketplaceRes) {
    if (m['status'] == 'sold') {
      soldCount++;
      totalRevenue += (m['price'] as int? ?? 0);
    }
  }

  return {
    'total_listings': housingRes.length + marketplaceRes.length,
    'sold_listings': soldCount,
    'active_listings': (housingRes.length + marketplaceRes.length) - soldCount,
    'total_revenue': totalRevenue,
  };
});
