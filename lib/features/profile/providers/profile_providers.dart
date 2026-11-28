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
  final raw = await supabase.rpc(
    'get_user_listing_stats',
    params: {'p_user_id': userId},
  );

  final data = Map<String, dynamic>.from(raw as Map);
  return {
    'total_listings': (data['total_listings'] as num?)?.toInt() ?? 0,
    'sold_listings': (data['sold_listings'] as num?)?.toInt() ?? 0,
    'active_listings': (data['active_listings'] as num?)?.toInt() ?? 0,
    'total_revenue': (data['total_revenue'] as num?)?.toInt() ?? 0,
  };
});
