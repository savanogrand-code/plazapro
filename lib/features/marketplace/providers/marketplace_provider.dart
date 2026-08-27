import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/marketplace_listing.dart';
import '../repositories/marketplace_repository.dart';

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

final trendingMarketplaceProvider = FutureProvider.autoDispose<List<MarketplaceListing>>((ref) async {
  final repository = ref.read(marketplaceRepositoryProvider);
  return repository.getTrendingListings(limit: 6);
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
