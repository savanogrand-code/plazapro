import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import '../models/offer_model.dart';
import '../models/review_model.dart';
import '../../../core/services/resend_service.dart';
import '../../../core/services/push_notification_service.dart';

final dealRepositoryProvider = Provider<DealRepository>((ref) {
  return DealRepository(
    Supabase.instance.client,
    ref.watch(pushNotificationServiceProvider),
  );
});

class DealRepository {
  final SupabaseClient _client;
  final PushNotificationService? _pushService;

  DealRepository(this._client, [this._pushService]);

  /// Streams the latest active offer for a given conversation
  Stream<DealOffer?> streamLatestOffer(String conversationId) {
    return _client
        .from('offers')
        .stream(primaryKey: ['id'])
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: false)
        .map((list) {
          if (list.isEmpty) return null;
          return DealOffer.fromJson(list.first);
        });
  }

  /// Creates a new offer
  Future<DealOffer> createOffer({
    required String conversationId,
    required String listingId,
    required String listingType,
    required String buyerId,
    required String sellerId,
    required double amount,
  }) async {
    final data = {
      'conversation_id': conversationId,
      'listing_id': listingId,
      'listing_type': listingType,
      'buyer_id': buyerId,
      'seller_id': sellerId,
      'amount': amount,
      'status': 'pending',
    };

    final res = await _client.from('offers').insert(data).select().single();
    final offer = DealOffer.fromJson(res);

    // Notify seller of incoming offer
    if (_pushService != null) {
      try {
        final buyerProfile = await _client.from('profiles').select('full_name').eq('id', buyerId).maybeSingle();
        final buyerName = buyerProfile?['full_name'] as String? ?? 'A student';
        final currency = NumberFormat.currency(symbol: '₦', decimalDigits: 0).format(amount);

        _pushService.sendNotificationToUser(
          recipientId: sellerId,
          title: 'New Offer: $currency 💰',
          body: '$buyerName made an offer on your listing.',
          type: 'offer',
          data: {
            'chat_id': conversationId,
            'offer_id': offer.id,
            'listing_id': listingId,
          },
        );
      } catch (e) {
        debugPrint('Error sending offer notification: $e');
      }
    }

    return offer;
  }

  /// Seller accepts an offer
  Future<void> acceptOffer(String offerId) async {
    final code = (1000 + Random().nextInt(9000)).toString();
    try {
      await _client.from('offers').update({
        'status': 'accepted',
        'handover_code': code,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', offerId);
    } catch (_) {
      // Fallback if handover_code column does not exist on legacy database schema
      await _client.from('offers').update({
        'status': 'accepted',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', offerId);
    }

    // Notify buyer
    if (_pushService != null) {
      try {
        final offer = await _client.from('offers').select().eq('id', offerId).maybeSingle();
        if (offer != null) {
          final buyerId = offer['buyer_id'] as String;
          final conversationId = offer['conversation_id'] as String;
          final amount = offer['amount'] as num;
          final currency = NumberFormat.currency(symbol: '₦', decimalDigits: 0).format(amount);

          _pushService.sendNotificationToUser(
            recipientId: buyerId,
            title: 'Offer Accepted! 🎉',
            body: 'Your offer of $currency was accepted. Tap to arrange meetup.',
            type: 'offer',
            data: {
              'chat_id': conversationId,
              'offer_id': offerId,
            },
          );
        }
      } catch (e) {
        debugPrint('Error sending accept offer notification: $e');
      }
    }
  }

  /// Seller declines an offer
  Future<void> declineOffer(String offerId) async {
    await _client.from('offers').update({
      'status': 'declined',
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', offerId);

    // Notify buyer
    if (_pushService != null) {
      try {
        final offer = await _client.from('offers').select().eq('id', offerId).maybeSingle();
        if (offer != null) {
          final buyerId = offer['buyer_id'] as String;
          final conversationId = offer['conversation_id'] as String;

          _pushService.sendNotificationToUser(
            recipientId: buyerId,
            title: 'Offer Declined',
            body: 'The seller was unable to accept your offer.',
            type: 'offer',
            data: {
              'chat_id': conversationId,
              'offer_id': offerId,
            },
          );
        }
      } catch (e) {
        debugPrint('Error sending decline offer notification: $e');
      }
    }
  }

  /// Seller counters an offer with a new price
  Future<void> counterOffer(String offerId, double counterAmount) async {
    await _client.from('offers').update({
      'status': 'countered',
      'counter_amount': counterAmount,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', offerId);

    // Notify buyer
    if (_pushService != null) {
      try {
        final offer = await _client.from('offers').select().eq('id', offerId).maybeSingle();
        if (offer != null) {
          final buyerId = offer['buyer_id'] as String;
          final conversationId = offer['conversation_id'] as String;
          final currency = NumberFormat.currency(symbol: '₦', decimalDigits: 0).format(counterAmount);

          _pushService.sendNotificationToUser(
            recipientId: buyerId,
            title: 'Counter Offer: $currency 🔄',
            body: 'The seller proposed a new price of $currency.',
            type: 'offer',
            data: {
              'chat_id': conversationId,
              'offer_id': offerId,
            },
          );
        }
      } catch (e) {
        debugPrint('Error sending counter offer notification: $e');
      }
    }
  }

  /// Seller confirms handover / marks listing as sold
  Future<void> sellerConfirmSale({
    required String offerId,
    required String listingId,
    required String listingType,
    required String buyerId,
    required double finalPrice,
  }) async {
    final now = DateTime.now().toUtc().toIso8601String();

    // Check if buyer has already confirmed
    final current = await _client.from('offers').select('buyer_confirmed_at').eq('id', offerId).maybeSingle();
    final bool buyerAlreadyConfirmed = current?['buyer_confirmed_at'] != null;

    final newStatus = buyerAlreadyConfirmed ? 'completed' : 'seller_confirmed';

    // 1. Update Offer
    await _client.from('offers').update({
      'status': newStatus,
      'seller_confirmed_at': now,
      'updated_at': now,
    }).eq('id', offerId);

    // 2. Update Listing status in DB to 'sold' or 'rented'
    if (listingType == 'housing') {
      await _client.from('listings').update({
        'status': 'rented',
        'tenant_id': buyerId,
        'rented_at': now,
      }).eq('id', listingId);
    } else {
      await _client.from('marketplace_listings').update({
        'status': 'sold',
        'buyer_id': buyerId,
        'sold_at': now,
        'sold_price': finalPrice,
      }).eq('id', listingId);
    }

    // 3. If deal is now fully completed, trigger Resend receipt
    if (newStatus == 'completed') {
      _dispatchDealCompletionEmails(offerId, listingId, listingType, finalPrice);
    }
  }

  /// Helper to trigger deal completion receipts in background
  void _dispatchDealCompletionEmails(String offerId, String listingId, String listingType, double price) async {
    try {
      final userEmail = _client.auth.currentUser?.email;
      if (userEmail != null && userEmail.isNotEmpty) {
        ResendService.sendDealReceiptEmail(
          toEmail: userEmail,
          userName: 'Campus Trader',
          itemTitle: listingType == 'housing' ? 'Campus Hostel Lodge' : 'Marketplace Item',
          amount: price.toInt(),
          otherPartyName: 'Verified Student',
          isBuyer: false,
          dealId: offerId,
        );
      }
    } catch (e) {
      debugPrint('Error dispatching deal completion receipt: $e');
    }
  }

  /// Buyer confirms received item
  Future<void> buyerConfirmReceipt({
    required String offerId,
    required String listingId,
    required String listingType,
  }) async {
    final now = DateTime.now().toUtc().toIso8601String();

    // Check if seller has already confirmed
    final current = await _client.from('offers').select('seller_confirmed_at').eq('id', offerId).maybeSingle();
    final bool sellerAlreadyConfirmed = current?['seller_confirmed_at'] != null;

    final newStatus = sellerAlreadyConfirmed ? 'completed' : 'buyer_confirmed';

    await _client.from('offers').update({
      'status': newStatus,
      'buyer_confirmed_at': now,
      'updated_at': now,
    }).eq('id', offerId);
  }

  /// Submit a review for a completed deal
  Future<void> submitReview({
    required String dealId,
    String? listingId,
    String? listingType,
    required String reviewerId,
    required String revieweeId,
    required int rating,
    String? comment,
  }) async {
    await _client.from('reviews').insert({
      'deal_id': dealId,
      'listing_id': listingId,
      'listing_type': listingType ?? 'marketplace',
      'reviewer_id': reviewerId,
      'reviewee_id': revieweeId,
      'rating': rating,
      if (comment != null && comment.trim().isNotEmpty) 'comment': comment.trim(),
    });
  }

  /// Check if user has already reviewed this deal
  Future<bool> hasUserReviewedDeal(String dealId, String userId) async {
    try {
      final res = await _client
          .from('reviews')
          .select('id')
          .eq('deal_id', dealId)
          .eq('reviewer_id', userId)
          .maybeSingle();
      return res != null;
    } catch (_) {
      return false;
    }
  }

  /// Get all reviews received by a user (host/seller)
  Future<List<ReviewModel>> getUserReviews(String userId) async {
    try {
      final res = await _client
          .from('reviews')
          .select()
          .eq('reviewee_id', userId)
          .order('created_at', ascending: false);
      return (res as List).map((json) => ReviewModel.fromJson(json)).toList();
    } catch (_) {
      return [];
    }
  }

  /// Get all reviews for a specific listing
  Future<List<ReviewModel>> getListingReviews(String listingId) async {
    try {
      final res = await _client
          .from('reviews')
          .select()
          .eq('listing_id', listingId)
          .order('created_at', ascending: false);
      return (res as List).map((json) => ReviewModel.fromJson(json)).toList();
    } catch (_) {
      return [];
    }
  }
}
