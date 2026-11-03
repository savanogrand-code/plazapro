import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/providers/campus_provider.dart';
import '../../../core/config/campus_config.dart';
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
    double? latitude,
    double? longitude,
    String? campusId,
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

      // Resolve coordinates and campus
      final activeCampus = _ref.read(activeCampusProvider);
      final finalCampusId = campusId ?? activeCampus.id;
      final coords = (latitude != null && longitude != null)
          ? LatLng(latitude, longitude)
          : CampusConfig.resolveCoordinatesForText(address, campus: activeCampus);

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
        'latitude': coords.latitude,
        'longitude': coords.longitude,
        'campus_id': finalCampusId,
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

class PaginatedHousingState {
  final List<HousingListing> listings;
  final bool isLoadingInitial;
  final bool isLoadingMore;
  final bool hasMore;
  final String? error;

  const PaginatedHousingState({
    this.listings = const [],
    this.isLoadingInitial = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.error,
  });

  PaginatedHousingState copyWith({
    List<HousingListing>? listings,
    bool? isLoadingInitial,
    bool? isLoadingMore,
    bool? hasMore,
    String? error,
  }) {
    return PaginatedHousingState(
      listings: listings ?? this.listings,
      isLoadingInitial: isLoadingInitial ?? this.isLoadingInitial,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      error: error,
    );
  }
}

class PaginatedHousingNotifier extends StateNotifier<PaginatedHousingState> {
  final HousingRepository _repository;
  final HousingFilters _filters;
  static const int _pageSize = 20;

  PaginatedHousingNotifier(this._repository, this._filters)
      : super(const PaginatedHousingState(isLoadingInitial: true)) {
    loadInitial();
  }

  Future<void> loadInitial() async {
    state = state.copyWith(isLoadingInitial: true, error: null);
    try {
      final items = await _repository.getActiveListings(
        limit: _pageSize,
        offset: 0,
        category: _filters.category,
        query: _filters.searchQuery,
        verifiedOnly: _filters.verifiedOnly,
        noSuddenIncrement: _filters.noSuddenIncrement,
      );
      state = PaginatedHousingState(
        listings: items,
        isLoadingInitial: false,
        isLoadingMore: false,
        hasMore: items.length >= _pageSize,
      );
    } catch (e) {
      state = state.copyWith(isLoadingInitial: false, error: e.toString());
    }
  }

  Future<void> loadMore() async {
    if (state.isLoadingMore || !state.hasMore || state.isLoadingInitial) return;

    state = state.copyWith(isLoadingMore: true);
    try {
      final currentCount = state.listings.length;
      final nextItems = await _repository.getActiveListings(
        limit: _pageSize,
        offset: currentCount,
        category: _filters.category,
        query: _filters.searchQuery,
        verifiedOnly: _filters.verifiedOnly,
        noSuddenIncrement: _filters.noSuddenIncrement,
      );

      state = state.copyWith(
        listings: [...state.listings, ...nextItems],
        isLoadingMore: false,
        hasMore: nextItems.length >= _pageSize,
      );
    } catch (e) {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  Future<void> refresh() async {
    await loadInitial();
  }
}

final paginatedHousingProvider =
    StateNotifierProvider.autoDispose<PaginatedHousingNotifier, PaginatedHousingState>((ref) {
  final repository = ref.watch(housingRepositoryProvider);
  final filters = ref.watch(housingFiltersProvider);
  return PaginatedHousingNotifier(repository, filters);
});

final filteredListingsProvider = Provider<AsyncValue<List<HousingListing>>>((ref) {
  final paginated = ref.watch(paginatedHousingProvider);
  if (paginated.isLoadingInitial) {
    return const AsyncValue.loading();
  }
  if (paginated.error != null && paginated.listings.isEmpty) {
    return AsyncValue.error(paginated.error!, StackTrace.current);
  }
  return AsyncValue.data(paginated.listings);
});
