import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/offer_model.dart';
import '../models/review_model.dart';
import '../repositories/deal_repository.dart';

final conversationOfferStreamProvider = StreamProvider.family<DealOffer?, String>((ref, conversationId) {
  final repo = ref.watch(dealRepositoryProvider);
  return repo.streamLatestOffer(conversationId);
});

final hasReviewedDealProvider = FutureProvider.family<bool, ({String dealId, String userId})>((ref, arg) async {
  final repo = ref.watch(dealRepositoryProvider);
  return repo.hasUserReviewedDeal(arg.dealId, arg.userId);
});

final userReviewsProvider = FutureProvider.family<List<ReviewModel>, String>((ref, userId) async {
  final repo = ref.watch(dealRepositoryProvider);
  return repo.getUserReviews(userId);
});

final listingReviewsProvider = FutureProvider.family<List<ReviewModel>, String>((ref, listingId) async {
  final repo = ref.watch(dealRepositoryProvider);
  return repo.getListingReviews(listingId);
});
