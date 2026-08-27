import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/marketplace_listing.dart';
import '../repositories/marketplace_repository.dart';

import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

final draftBubbleProvider = StateProvider<bool>((ref) => false);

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
      final newList = await repository.getTrendingListings(limit: 6);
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
    String? description,
    String? locationText,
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

      final data = {
        'seller_id': user.id,
        'title': title,
        'category': category,
        'condition': condition,
        'price': price,
        'photos': photoUrls,
        if (description != null && description.isNotEmpty)
          'description': description,
        if (locationText != null && locationText.isNotEmpty)
          'location_text': locationText,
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
