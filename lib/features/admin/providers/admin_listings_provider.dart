import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../housing/models/housing_listing.dart';
import '../../marketplace/models/marketplace_listing.dart';
import '../../services/models/service_model.dart';
import 'admin_campus_provider.dart';

enum AdminListingTab {
  marketplace,
  housing,
  services,
}

final adminListingTabProvider = StateProvider<AdminListingTab>((ref) => AdminListingTab.marketplace);
final adminListingSearchProvider = StateProvider<String>((ref) => '');

final adminMarketplaceListingsProvider = FutureProvider<List<MarketplaceListing>>((ref) async {
  final campus = ref.watch(adminCampusProvider);
  try {
    final res = await Supabase.instance.client
        .from('marketplace_listings')
        .select()
        .inCampus(campus)
        .order('created_at', ascending: false)
        .limit(200);
    return (res as List).map((e) => MarketplaceListing.fromJson(e)).toList();
  } catch (e) {
    return [];
  }
});

final adminHousingListingsProvider = FutureProvider<List<HousingListing>>((ref) async {
  final campus = ref.watch(adminCampusProvider);
  try {
    final res = await Supabase.instance.client
        .from('listings')
        .select()
        .inCampus(campus)
        .order('created_at', ascending: false)
        .limit(200);
    return (res as List).map((e) => HousingListing.fromJson(e)).toList();
  } catch (e) {
    return [];
  }
});

final adminServicesListingsProvider = FutureProvider<List<CampusService>>((ref) async {
  final rows = await Supabase.instance.client
      .from('campus_services')
      .select()
      .inCampus(ref.watch(adminCampusProvider))
      .order('created_at', ascending: false)
      .limit(200);
  return rows.map(CampusService.fromJson).toList();
});

class AdminListingsController extends StateNotifier<AsyncValue<void>> {
  final Ref ref;
  AdminListingsController(this.ref) : super(const AsyncValue.data(null));

  Future<bool> deleteMarketplaceListing(String id) async {
    try {
      await Supabase.instance.client.from('marketplace_listings').delete().eq('id', id);
      ref.invalidate(adminMarketplaceListingsProvider);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteHousingListing(String id) async {
    try {
      await Supabase.instance.client.from('listings').delete().eq('id', id);
      ref.invalidate(adminHousingListingsProvider);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteService(String id) async {
    try {
      await Supabase.instance.client.from('campus_services').delete().eq('id', id);
      ref.invalidate(adminServicesListingsProvider);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> toggleHousingStatus(String id, String currentStatus) async {
    final newStatus = currentStatus == 'active' ? 'delisted' : 'active';
    try {
      await Supabase.instance.client.from('listings').update({'status': newStatus}).eq('id', id);
      ref.invalidate(adminHousingListingsProvider);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> toggleHousingVerification(String id, bool currentVerified) async {
    final newVerified = !currentVerified;
    try {
      await Supabase.instance.client.from('listings').update({'is_verified': newVerified}).eq('id', id);
      ref.invalidate(adminHousingListingsProvider);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> toggleMarketplaceStatus(String id, String currentStatus) async {
    final newStatus = currentStatus == 'active' ? 'delisted' : 'active';
    try {
      await Supabase.instance.client.from('marketplace_listings').update({'status': newStatus}).eq('id', id);
      ref.invalidate(adminMarketplaceListingsProvider);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> toggleServiceStatus(String id, String currentStatus) async {
    final newStatus = currentStatus == 'active' ? 'paused' : 'active';
    try {
      await Supabase.instance.client.from('campus_services').update({
        'status': newStatus,
      }).eq('id', id);
      ref.invalidate(adminServicesListingsProvider);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> boostMarketplaceListing(String id, int days) async {
    final expiresAt = DateTime.now().add(Duration(days: days)).toIso8601String();
    try {
      await Supabase.instance.client.from('marketplace_listings').update({
        'is_boosted': true,
        'boost_expires_at': expiresAt,
      }).eq('id', id);
      ref.invalidate(adminMarketplaceListingsProvider);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> removeMarketplaceBoost(String id) async {
    try {
      await Supabase.instance.client.from('marketplace_listings').update({
        'is_boosted': false,
        'boost_expires_at': null,
      }).eq('id', id);
      ref.invalidate(adminMarketplaceListingsProvider);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> boostHousingListing(String id, int days) async {
    final expiresAt = DateTime.now().add(Duration(days: days)).toIso8601String();
    try {
      await Supabase.instance.client.from('listings').update({
        'is_boosted': true,
        'boost_expires_at': expiresAt,
      }).eq('id', id);
      ref.invalidate(adminHousingListingsProvider);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> removeHousingBoost(String id) async {
    try {
      await Supabase.instance.client.from('listings').update({
        'is_boosted': false,
        'boost_expires_at': null,
      }).eq('id', id);
      ref.invalidate(adminHousingListingsProvider);
      return true;
    } catch (_) {
      return false;
    }
  }
}

final adminListingsControllerProvider =
    StateNotifierProvider<AdminListingsController, AsyncValue<void>>((ref) {
  return AdminListingsController(ref);
});
