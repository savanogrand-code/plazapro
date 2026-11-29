import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/providers/campus_provider.dart';
import '../../../core/config/campus_config.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/marketplace_listing.dart';
import '../repositories/marketplace_repository.dart';

import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

final draftBubbleProvider = StateProvider<bool>((ref) => false);

final marketplaceSearchQueryProvider = StateProvider<String>((ref) => '');
final marketplaceSelectedCategoryProvider = StateProvider<String>((ref) => 'All');

typedef MarketplaceFilter = ({String query, String category});

final marketplaceListingsProvider = FutureProvider.family<List<MarketplaceListing>, MarketplaceFilter>((
  ref,
  filter,
) async {
  final repository = ref.watch(marketplaceRepositoryProvider);
  return await repository.getActiveListings(
    query: filter.query,
    category: filter.category,
  );
});

class TrendingMarketplaceNotifier extends StateNotifier<AsyncValue<List<MarketplaceListing>>> {
  final MarketplaceRepository repository;

  TrendingMarketplaceNotifier(this.repository) : super(const AsyncValue.loading()) {
    _init();
  }

  Future<void> _init() async {
    state = const AsyncValue.loading();
    final prefs = await SharedPreferences.getInstance();
    
    try {
      final cachedString = prefs.getString('cache_trending_marketplace');
      if (cachedString != null) {
        final List<dynamic> decoded = jsonDecode(cachedString);
        final cachedList = decoded.map((e) => MarketplaceListing.fromJson(e as Map<String, dynamic>)).toList();
        state = AsyncValue.data(cachedList);
      }
    } catch (_) {}

    try {
      final newList = await repository.getTrendingListings(limit: 10);
      state = AsyncValue.data(newList);
      prefs.setString('cache_trending_marketplace', jsonEncode(newList.map((e) => e.toJson()).toList()));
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

final trendingMarketplaceProvider = StateNotifierProvider.autoDispose<TrendingMarketplaceNotifier, AsyncValue<List<MarketplaceListing>>>((ref) {
  final repository = ref.watch(marketplaceRepositoryProvider);
  return TrendingMarketplaceNotifier(repository);
});

// ── Paginated Marketplace ──

class PaginatedMarketplaceState {
  final List<MarketplaceListing> listings;
  final bool isLoadingInitial;
  final bool isLoadingMore;
  final bool hasMore;
  final String? error;

  const PaginatedMarketplaceState({
    this.listings = const [],
    this.isLoadingInitial = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.error,
  });

  PaginatedMarketplaceState copyWith({
    List<MarketplaceListing>? listings,
    bool? isLoadingInitial,
    bool? isLoadingMore,
    bool? hasMore,
    String? error,
  }) {
    return PaginatedMarketplaceState(
      listings: listings ?? this.listings,
      isLoadingInitial: isLoadingInitial ?? this.isLoadingInitial,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      error: error,
    );
  }
}

class PaginatedMarketplaceNotifier extends StateNotifier<PaginatedMarketplaceState> {
  final MarketplaceRepository _repository;
  final String _query;
  final String _category;
  static const int _pageSize = 20;

  PaginatedMarketplaceNotifier(this._repository, this._query, this._category)
      : super(const PaginatedMarketplaceState(isLoadingInitial: true)) {
    loadInitial();
  }

  Future<void> loadInitial() async {
    state = state.copyWith(isLoadingInitial: true, error: null);
    try {
      final items = await _repository.getActiveListings(
        limit: _pageSize,
        offset: 0,
        category: _category,
        query: _query,
      );
      state = PaginatedMarketplaceState(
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
        category: _category,
        query: _query,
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

final paginatedMarketplaceProvider =
    StateNotifierProvider.autoDispose<PaginatedMarketplaceNotifier, PaginatedMarketplaceState>((ref) {
  final repository = ref.watch(marketplaceRepositoryProvider);
  final query = ref.watch(marketplaceSearchQueryProvider);
  final category = ref.watch(marketplaceSelectedCategoryProvider);
  return PaginatedMarketplaceNotifier(repository, query, category);
});

class CreateMarketplaceListingController
    extends StateNotifier<AsyncValue<void>> {
  final MarketplaceRepository _repository;
  final Ref _ref;

  CreateMarketplaceListingController(this._repository, this._ref)
    : super(const AsyncValue.data(null));

  Future<void> submitListing({
    required String title,
    required String category,
    required String condition,
    required int price,
    required List<XFile> photos,
    XFile? videoFile,
    String? description,
    String? locationText,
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
      final photoUrls = <String>[];
      for (final photo in photos) {
        final url = await _repository.uploadPhoto(user.id, photo);
        photoUrls.add(url);
      }

      String? videoUrl;
      if (videoFile != null) {
        videoUrl = await _repository.uploadVideo(user.id, videoFile);
      }

      // Resolve coordinates and campus
      final activeCampus = _ref.read(activeCampusProvider);
      final finalCampusId = campusId ?? activeCampus.id;
      final coords = (latitude != null && longitude != null)
          ? LatLng(latitude, longitude)
          : CampusConfig.resolveCoordinatesForText(locationText ?? '', campus: activeCampus);

      final data = {
        'seller_id': user.id,
        'title': title,
        'category': category,
        'condition': condition,
        'price': price,
        'photos': photoUrls,
        if (videoUrl != null) 'video_url': videoUrl,
        if (description != null && description.isNotEmpty)
          'description': description,
        if (locationText != null && locationText.isNotEmpty)
          'location_text': locationText,
        'latitude': coords.latitude,
        'longitude': coords.longitude,
        'campus_id': finalCampusId,
        'status': 'active',
      };

      await _repository.createListing(data);
      _ref.invalidate(marketplaceListingsProvider);
    });
  }
}

final createMarketplaceListingControllerProvider =
    StateNotifierProvider<CreateMarketplaceListingController, AsyncValue<void>>(
      (ref) {
        return CreateMarketplaceListingController(
          ref.watch(marketplaceRepositoryProvider),
          ref,
        );
      },
    );
