import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../auth/providers/auth_provider.dart';

class FavoriteListing {
  final String id;
  final String listingId;
  final String listingType;
  final String? collectionId;

  FavoriteListing({
    required this.id,
    required this.listingId,
    required this.listingType,
    this.collectionId,
  });

  factory FavoriteListing.fromJson(Map<String, dynamic> json) {
    return FavoriteListing(
      id: json['id'] as String,
      listingId: json['listing_id'] as String,
      listingType: json['listing_type'] as String,
      collectionId: json['collection_id'] as String?,
    );
  }
}

final favoritesRepositoryProvider = Provider<FavoritesRepository>((ref) {
  return FavoritesRepository(Supabase.instance.client);
});

class FavoritesRepository {
  final SupabaseClient _client;
  FavoritesRepository(this._client);

  Future<List<FavoriteListing>> getUserFavorites(String userId) async {
    final response = await _client
        .from('favorites')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return (response as List).map((e) => FavoriteListing.fromJson(e)).toList();
  }

  Future<void> toggleFavorite({
    required String userId,
    required String listingId,
    required String listingType,
    required bool isCurrentlyFavorited,
    String? collectionId,
  }) async {
    if (isCurrentlyFavorited) {
      await _client
          .from('favorites')
          .delete()
          .eq('user_id', userId)
          .eq('listing_id', listingId)
          .eq('listing_type', listingType);
    } else {
      final data = {
        'user_id': userId,
        'listing_id': listingId,
        'listing_type': listingType,
      };
      if (collectionId != null) {
        data['collection_id'] = collectionId;
      }
      await _client.from('favorites').insert(data);
    }
  }
}

final userFavoritesProvider = FutureProvider<List<FavoriteListing>>((
  ref,
) async {
  final user = ref.watch(authUserProvider).value;
  if (user == null) return [];
  return ref.watch(favoritesRepositoryProvider).getUserFavorites(user.id);
});

final optimisticFavoriteOverridesProvider =
    StateProvider<Map<String, bool>>((ref) => {});

final isFavoriteProvider = Provider.family<bool, String>((ref, listingId) {
  final overrides = ref.watch(optimisticFavoriteOverridesProvider);
  if (overrides.containsKey(listingId)) {
    return overrides[listingId]!;
  }
  final favorites = ref.watch(userFavoritesProvider).value ?? [];
  return favorites.any((f) => f.listingId == listingId);
});

class ToggleFavoriteController extends StateNotifier<AsyncValue<void>> {
  final FavoritesRepository _repo;
  final Ref _ref;

  ToggleFavoriteController(this._repo, this._ref)
    : super(const AsyncValue.data(null));

  void _setOptimistic(String listingId, bool? value) {
    final current = Map<String, bool>.from(
      _ref.read(optimisticFavoriteOverridesProvider),
    );
    if (value == null) {
      current.remove(listingId);
    } else {
      current[listingId] = value;
    }
    _ref.read(optimisticFavoriteOverridesProvider.notifier).state = current;
  }

  Future<void> toggle(
    String listingId,
    String listingType,
    bool isCurrentlyFavorited, {
    String? collectionId,
  }) async {
    final user = _ref.read(authUserProvider).value;
    if (user == null) return;

    // Optimistic UI update: flip heart immediately before network round-trip
    _setOptimistic(listingId, !isCurrentlyFavorited);

    state = await AsyncValue.guard(() async {
      try {
        await _repo.toggleFavorite(
          userId: user.id,
          listingId: listingId,
          listingType: listingType,
          isCurrentlyFavorited: isCurrentlyFavorited,
          collectionId: collectionId,
        );
        final _ = await _ref.refresh(userFavoritesProvider.future);
      } finally {
        _setOptimistic(listingId, null);
      }
    });
  }

  Future<void> toggleSimple(
    String listingId,
    String listingType, {
    String? collectionId,
  }) async {
    final user = _ref.read(authUserProvider).value;
    if (user == null) return;
    final isCurrentlyFav = _ref.read(isFavoriteProvider(listingId));
    await toggle(listingId, listingType, isCurrentlyFav, collectionId: collectionId);
  }
}

final toggleFavoriteControllerProvider =
    StateNotifierProvider<ToggleFavoriteController, AsyncValue<void>>((ref) {
      return ToggleFavoriteController(
        ref.watch(favoritesRepositoryProvider),
        ref,
      );
    });
