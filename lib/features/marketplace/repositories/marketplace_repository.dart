import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:path/path.dart' as p;

import '../../../core/services/cloudinary_service.dart';
import '../models/marketplace_listing.dart';

final marketplaceRepositoryProvider = Provider<MarketplaceRepository>((ref) {
  return MarketplaceRepository(Supabase.instance.client);
});

class MarketplaceRepository {
  final SupabaseClient _client;
  static const _bucketName = 'marketplace-photos';

  MarketplaceRepository(this._client);

  Future<List<MarketplaceListing>> getTrendingListings({int limit = 10}) async {
    try {
      try {
        final response = await _client
            .from('marketplace_listings')
            .select()
            .eq('status', 'active')
            .order('is_featured', ascending: false)
            .order('bumped_at', ascending: false, nullsFirst: false)
            .order('created_at', ascending: false)
            .limit(limit);
        return response.map((json) => MarketplaceListing.fromJson(json)).toList();
      } catch (e) {
        debugPrint('Monetization sort unavailable for marketplace, falling back to created_at: $e');
        final response = await _client
            .from('marketplace_listings')
            .select()
            .eq('status', 'active')
            .order('created_at', ascending: false)
            .limit(limit);
        return response.map((json) => MarketplaceListing.fromJson(json)).toList();
      }
    } catch (e) {
      debugPrint('Marketplace Fetch Error: $e');
      rethrow;
    }
  }

  Future<List<MarketplaceListing>> getActiveListings({
    int limit = 20,
    int offset = 0,
    String? category,
    String? query,
  }) async {
    var queryBuilder = _client
        .from('marketplace_listings')
        .select()
        .eq('status', 'active');

    if (category != null && category != 'All' && category.isNotEmpty) {
      queryBuilder = queryBuilder.eq('category', category);
    }

    if (query != null && query.trim().isNotEmpty) {
      final q = query.trim();
      queryBuilder = queryBuilder.or('title.ilike.%$q%,description.ilike.%$q%');
    }

    List<dynamic> response;
    try {
      response = await queryBuilder
          .order('is_featured', ascending: false)
          .order('bumped_at', ascending: false, nullsFirst: false)
          .order('created_at', ascending: false)
          .range(offset, offset + limit - 1);
    } catch (e) {
      debugPrint('Monetization sort unavailable for marketplace, falling back to created_at: $e');
      response = await queryBuilder
          .order('created_at', ascending: false)
          .range(offset, offset + limit - 1);
    }

    return (response)
        .map(
          (json) => MarketplaceListing.fromJson(json as Map<String, dynamic>),
        )
        .toList();
  }

  Future<MarketplaceListing?> getListingById(String id) async {
    try {
      final response = await _client
          .from('marketplace_listings')
          .select()
          .eq('id', id)
          .maybeSingle();
      if (response == null) return null;
      return MarketplaceListing.fromJson(response);
    } catch (_) {
      return null;
    }
  }

  Future<String> uploadPhoto(String userId, XFile file) async {
    try {
      final cloudinaryUrl = await CloudinaryService.uploadMarketplacePhoto(file);
      if (cloudinaryUrl != null) {
        return cloudinaryUrl;
      }
    } catch (e) {
      // Fallback to Supabase
    }

    final extension = p.extension(file.name);
    final fileName =
        '$userId/${DateTime.now().millisecondsSinceEpoch}$extension';

    final bytes = await file.readAsBytes();

    await _client.storage
        .from(_bucketName)
        .uploadBinary(
          fileName,
          bytes,
          fileOptions: const FileOptions(cacheControl: '3600', upsert: true),
        );

    return _client.storage.from(_bucketName).getPublicUrl(fileName);
  }

  Future<MarketplaceListing> createListing(Map<String, dynamic> data) async {
    final response = await _client
        .from('marketplace_listings')
        .insert(data)
        .select()
        .single();

    return MarketplaceListing.fromJson(response);
  }

  Future<void> updateListingStatus(String listingId, String status) async {
    await _client.from('marketplace_listings').update({
      'status': status,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', listingId);
  }

  Future<void> updateListing(String listingId, Map<String, dynamic> data) async {
    final updatePayload = Map<String, dynamic>.from(data);
    updatePayload['updated_at'] = DateTime.now().toIso8601String();
    await _client.from('marketplace_listings').update(updatePayload).eq('id', listingId);
  }

  Future<void> deleteListing(String listingId) async {
    await _client.from('marketplace_listings').delete().eq('id', listingId);
  }
}
