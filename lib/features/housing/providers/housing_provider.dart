import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/housing_listing.dart';
import '../repositories/housing_repository.dart';

import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

final listingsProvider = FutureProvider<List<HousingListing>>((ref) async {
  final repository = ref.watch(housingRepositoryProvider);
  return await repository.getActiveListings();
});

class FeaturedHousingNotifier extends StateNotifier<AsyncValue<List<HousingListing>>> {
  final HousingRepository repository;

  FeaturedHousingNotifier(this.repository) : super(const AsyncValue.loading()) {
    _init();
  }

  Future<void> _init() async {
    state = const AsyncValue.loading();
    final prefs = await SharedPreferences.getInstance();
    
    try {
      final cachedString = prefs.getString('cache_featured_housing');
      if (cachedString != null) {
        final List<dynamic> decoded = jsonDecode(cachedString);
        final cachedList = decoded.map((e) => HousingListing.fromJson(e as Map<String, dynamic>)).toList();
        state = AsyncValue.data(cachedList);
      }
    } catch (_) {}

    try {
      final newList = await repository.getFeaturedListings(limit: 5);
      state = AsyncValue.data(newList);
      prefs.setString('cache_featured_housing', jsonEncode(newList.map((e) => e.toJson()).toList()));
    } catch (e, st) {
      if (!state.hasValue) {
        state = AsyncValue.error(e, st);
      }
    }
  }

  Future<void> refresh() async {
    await _init();
  }
}

final featuredHousingProvider = StateNotifierProvider.autoDispose<FeaturedHousingNotifier, AsyncValue<List<HousingListing>>>((ref) {
  final repository = ref.watch(housingRepositoryProvider);
  return FeaturedHousingNotifier(repository);
});

class CreateListingController extends StateNotifier<AsyncValue<void>> {
  final HousingRepository _repository;
  final Ref _ref;

  CreateListingController(this._repository, this._ref)
    : super(const AsyncValue.data(null));

  Future<void> submitListing({
    required String title,
    required String category,
    required int rentAmount,
    required String rentPeriod,
    required String address,
    required List<String> amenities,
    required bool noSuddenIncrement,
    required List<XFile> photos,
    String? videoUrl,
    String? description,
    String? houseRules,
  }) async {
    state = const AsyncValue.loading();
    final user = _ref.read(authUserProvider).value;

    if (user == null) {
      state = AsyncValue.error('User not authenticated', StackTrace.current);
      return;
    }

    state = await AsyncValue.guard(() async {
      // 1. Upload all photos
      final photoUrls = <String>[];
      for (final photo in photos) {
        final url = await _repository.uploadPhoto(user.id, photo);
        photoUrls.add(url);
      }

      // 2. Create listing
      final data = {
        'owner_id': user.id,
        'title': title,
        'category': category,
        'rent_amount': rentAmount,
        'rent_period': rentPeriod,
        'address': address,
        'amenities': amenities,
        'no_sudden_increment': noSuddenIncrement,
        'photos': photoUrls,
        if (videoUrl != null && videoUrl.isNotEmpty)
          'video_url': videoUrl,
        if (description != null && description.isNotEmpty)
          'description': description,
        if (houseRules != null && houseRules.isNotEmpty)
          'house_rules': houseRules,
        'status': 'active',
      };

      await _repository.createListing(data);

      // 3. Refresh feed
      _ref.invalidate(listingsProvider);
    });
  }
}

final createListingControllerProvider =
    StateNotifierProvider<CreateListingController, AsyncValue<void>>((ref) {
      return CreateListingController(ref.watch(housingRepositoryProvider), ref);
    });

// Filters
class HousingFilters {
  final String searchQuery;
  final String category;
  final bool verifiedOnly;
  final bool noSuddenIncrement;

  HousingFilters({
    this.searchQuery = '',
    this.category = 'All',
    this.verifiedOnly = false,
    this.noSuddenIncrement = false,
  });

  HousingFilters copyWith({
    String? searchQuery,
    String? category,
    bool? verifiedOnly,
    bool? noSuddenIncrement,
  }) {
    return HousingFilters(
      searchQuery: searchQuery ?? this.searchQuery,
      category: category ?? this.category,
      verifiedOnly: verifiedOnly ?? this.verifiedOnly,
      noSuddenIncrement: noSuddenIncrement ?? this.noSuddenIncrement,
    );
  }
}

final housingFiltersProvider = StateProvider<HousingFilters>(
  (ref) => HousingFilters(),
);

final filteredListingsProvider = FutureProvider<List<HousingListing>>((
  ref,
) async {
  final listings = await ref.watch(listingsProvider.future);
  final filters = ref.watch(housingFiltersProvider);

  return listings.where((listing) {
    if (filters.category != 'All' && listing.category != filters.category) {
      return false;
    }
    if (filters.verifiedOnly && !listing.isVerified) return false;
    if (filters.noSuddenIncrement && !listing.noSuddenIncrement) return false;

    if (filters.searchQuery.isNotEmpty) {
      final q = filters.searchQuery.toLowerCase();
      final titleMatch = listing.title.toLowerCase().contains(q);
      final addressMatch = (listing.address ?? '').toLowerCase().contains(q);
      if (!titleMatch && !addressMatch) return false;
    }

    return true;
  }).toList();
});
