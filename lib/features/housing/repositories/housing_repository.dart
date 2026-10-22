import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:path/path.dart' as p;

import '../../../core/services/cloudinary_service.dart';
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
      final q = query.trim();
      queryBuilder = queryBuilder.or('title.ilike.%$q%,address.ilike.%$q%');
    }

    List<dynamic> response;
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

    return (response)
        .map((json) => HousingListing.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  Future<HousingListing> getListingById(String id) async {
    final response = await _client
        .from('listings')
        .select()
        .eq('id', id)
        .single();

    return HousingListing.fromJson(response);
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

