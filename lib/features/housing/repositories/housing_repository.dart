import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:path/path.dart' as p;

import '../../../core/services/cloudinary_service.dart';
import '../../../core/services/plaza_cache_service.dart';
import '../models/housing_listing.dart';

final housingRepositoryProvider = Provider<HousingRepository>((ref) {
  return HousingRepository(Supabase.instance.client);
});

class HousingRepository {
  final SupabaseClient _client;
  static const _bucketName = 'listing-photos';

  HousingRepository(this._client);

  Future<List<HousingListing>> getFeaturedListings({int limit = 5}) async {
    try {
      try {
        final response = await _client
            .from('listings')
            .select()
            .order('is_featured', ascending: false)
            .order('bumped_at', ascending: false, nullsFirst: false)
            .order('created_at', ascending: false)
            .limit(limit);
        return response.map((json) => HousingListing.fromJson(json)).toList();
      } catch (e) {
        debugPrint('Monetization sort unavailable for listings, falling back to created_at: $e');
        final response = await _client
            .from('listings')
            .select()
            .order('created_at', ascending: false)
            .limit(limit);
        return response.map((json) => HousingListing.fromJson(json)).toList();
      }
    } catch (e) {
      debugPrint('Housing Fetch Error: $e');
      rethrow;
    }
  }

  Future<List<HousingListing>> getActiveListings({
    int limit = 20,
    int offset = 0,
    String? category,
    String? query,
    bool? verifiedOnly,
    bool? noSuddenIncrement,
  }) async {
    var queryBuilder = _client
        .from('listings')
        .select()
        .eq('status', 'active');

    if (category != null && category != 'All' && category.isNotEmpty) {
      queryBuilder = queryBuilder.eq('category', category);
    }

    if (verifiedOnly == true) {
      queryBuilder = queryBuilder.eq('is_verified', true);
    }

    if (noSuddenIncrement == true) {
      queryBuilder = queryBuilder.eq('no_sudden_increment', true);
    }

    if (query != null && query.trim().isNotEmpty) {
      final q = query.trim().replaceAll(RegExp(r'[,().\\]'), ' ').trim();
      if (q.isNotEmpty) {
        queryBuilder = queryBuilder.or('title.ilike.%$q%,address.ilike.%$q%');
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
        debugPrint('Monetization sort unavailable for listings, falling back to created_at: $e');
        response = await queryBuilder
            .order('created_at', ascending: false)
            .range(offset, offset + limit - 1);
      }

      if (isDefaultFeed && response.isNotEmpty) {
        unawaited(PlazaCacheService.set('housing_active_feed', response, ttl: const Duration(minutes: 30)));
      }
    } catch (networkError) {
      debugPrint('Housing network error (checking offline cache): $networkError');
      if (isDefaultFeed) {
        final cached = await PlazaCacheService.getList(
          'housing_active_feed',
          itemParser: (json) => HousingListing.fromJson(json),
        );
        if (cached != null && cached.isNotEmpty) {
          debugPrint('HousingRepository: Resiliently serving ${cached.length} listings from offline cache');
          return cached;
        }
      }
      rethrow;
    }

    return (response)
        .map((json) => HousingListing.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  Future<HousingListing> getListingById(String id) async {
    try {
      final response = await _client
          .from('listings')
          .select()
          .eq('id', id)
          .single();

      unawaited(PlazaCacheService.set('housing_listing_$id', response, ttl: const Duration(hours: 1)));
      return HousingListing.fromJson(response);
    } catch (networkError) {
      debugPrint('Listing detail network error (checking offline cache): $networkError');
      final cached = await PlazaCacheService.get(
        'housing_listing_$id',
        parser: (json) => HousingListing.fromJson(json as Map<String, dynamic>),
      );
      if (cached != null) return cached;
      rethrow;
    }
  }

  Future<String> uploadPhoto(String userId, XFile file) async {
    try {
      final cloudinaryUrl = await CloudinaryService.uploadListingPhoto(file, folder: 'plaza/listings');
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
    final fileSize = await file.length();
    const maxVideoBytes = 50 * 1024 * 1024; // 50 MB safety ceiling to prevent memory pressure
    if (fileSize > maxVideoBytes) {
      throw Exception('Video tour exceeds the 50MB limit. Please compress the video before uploading.');
    }

    final extension = p.extension(file.name).isEmpty ? '.mp4' : p.extension(file.name);
    final fileName = '$userId/video_${DateTime.now().millisecondsSinceEpoch}$extension';

    final bytes = await file.readAsBytes();

    try {
      await _client.storage
          .from('listing-videos')
          .uploadBinary(
            fileName,
            bytes,
            fileOptions: const FileOptions(cacheControl: '3600', upsert: true, contentType: 'video/mp4'),
          );
      return _client.storage.from('listing-videos').getPublicUrl(fileName);
    } catch (_) {
      await _client.storage
          .from(_bucketName)
          .uploadBinary(
            fileName,
            bytes,
            fileOptions: const FileOptions(cacheControl: '3600', upsert: true, contentType: 'video/mp4'),
          );
      return _client.storage.from(_bucketName).getPublicUrl(fileName);
    }
  }

  Future<HousingListing> createListing(Map<String, dynamic> listingData) async {
    final response = await _client
        .from('listings')
        .insert(listingData)
        .select()
        .single();

    return HousingListing.fromJson(response);
  }

  Future<void> updateListingStatus(String listingId, String status) async {
    await _client.from('listings').update({
      'status': status,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', listingId);
  }

  Future<void> updateListing(String listingId, Map<String, dynamic> data) async {
    final updatePayload = Map<String, dynamic>.from(data);
    updatePayload['updated_at'] = DateTime.now().toIso8601String();
    await _client.from('listings').update(updatePayload).eq('id', listingId);
  }

  Future<void> deleteListing(String listingId) async {
    await _client.from('listings').delete().eq('id', listingId);
  }
}

