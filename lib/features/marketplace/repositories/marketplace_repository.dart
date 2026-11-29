import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:path/path.dart' as p;

import '../../../core/services/cloudinary_service.dart';
import '../../../core/services/plaza_cache_service.dart';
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
      final q = query.trim().replaceAll(RegExp(r'[,().\\]'), ' ').trim();
      if (q.isNotEmpty) {
        queryBuilder = queryBuilder.or('title.ilike.%$q%,description.ilike.%$q%');
      }
    }

    final isDefaultFeed = (query == null || query.trim().isEmpty) &&
        (category == null || category == 'All') &&
        offset == 0;
    List<dynamic> response;
    try {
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

      if (isDefaultFeed && response.isNotEmpty) {
        unawaited(PlazaCacheService.set('marketplace_active_feed', response, ttl: const Duration(minutes: 30)));
      }
    } catch (networkError) {
      debugPrint('Marketplace network error (checking offline cache): $networkError');
      if (isDefaultFeed) {
        final cached = await PlazaCacheService.getList(
          'marketplace_active_feed',
          itemParser: (json) => MarketplaceListing.fromJson(json),
        );
        if (cached != null && cached.isNotEmpty) {
          debugPrint('MarketplaceRepository: Resiliently serving ${cached.length} items from offline cache');
          return cached;
        }
      }
      rethrow;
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
      unawaited(PlazaCacheService.set('marketplace_listing_$id', response, ttl: const Duration(hours: 1)));
      return MarketplaceListing.fromJson(response);
    } catch (_) {
      final cached = await PlazaCacheService.get(
        'marketplace_listing_$id',
        parser: (json) => MarketplaceListing.fromJson(json as Map<String, dynamic>),
      );
      if (cached != null) return cached;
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

  Future<String> uploadVideo(String userId, XFile file) async {
    final bytes = await file.readAsBytes();
    if (bytes.lengthInBytes > 50 * 1024 * 1024) {
      throw Exception('Video exceeds the 50MB limit. Please trim or compress the video before uploading.');
    }

    try {
      final cloudinaryUrl = await CloudinaryService.uploadVideo(file);
      if (cloudinaryUrl != null) {
        return cloudinaryUrl;
      }
    } catch (_) {
      // Fallback to Supabase storage bucket
    }

    final rawExt = p.extension(file.name);
    final extension = rawExt.isNotEmpty ? rawExt : '.mp4';
    final fileName = '$userId/marketplace_video_${DateTime.now().millisecondsSinceEpoch}$extension';

    await _client.storage
        .from('listing-videos')
        .uploadBinary(
          fileName,
          bytes,
          fileOptions: const FileOptions(cacheControl: '3600', upsert: true, contentType: 'video/mp4'),
        );

    return _client.storage.from('listing-videos').getPublicUrl(fileName);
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
