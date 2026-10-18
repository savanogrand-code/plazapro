import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/payment_model.dart';

final paystackServiceProvider = Provider<PaystackService>((ref) {
  try {
    return PaystackService(Supabase.instance.client);
  } catch (_) {
    return PaystackService(null);
  }
});

class PaystackService {
  final SupabaseClient? _client;

  PaystackService([this._client]);

  /// Initializes a Paystack transaction securely via the Supabase Edge Function
  Future<PaystackInitializeResult> initializePayment({
    required int amount, // in Naira
    required String purpose, // 'event_ticket', 'listing_bump', 'marketplace_deal'
    String? email,
    Map<String, dynamic>? metadata,
    String? callbackUrl,
  }) async {
    if (_client == null) {
      debugPrint('PaystackService: Supabase uninitialized, mock success returned.');
      final ref = 'PLZ_MOCK_${DateTime.now().millisecondsSinceEpoch}';
      return PaystackInitializeResult(
        isSuccess: true,
        reference: ref,
        authorizationUrl: 'https://checkout.paystack.com/mock/$ref',
        accessCode: 'mock_access_code',
      );
    }

    try {
      final res = await _client.functions.invoke(
        'paystack-checkout',
        body: {
          'action': 'initialize',
          'amount': amount,
          'purpose': purpose,
          'email': ?email,
          'metadata': ?metadata,
          'callback_url': ?callbackUrl,
        },
      );

      final data = res.data is Map ? (res.data as Map<String, dynamic>) : <String, dynamic>{};

      if (res.status == 200 && data['success'] == true) {
        return PaystackInitializeResult(
          isSuccess: true,
          authorizationUrl: data['authorization_url'] as String?,
          accessCode: data['access_code'] as String?,
          reference: data['reference'] as String?,
        );
      } else {
        return PaystackInitializeResult(
          isSuccess: false,
          message: data['error'] as String? ?? 'Could not initialize payment.',
        );
      }
    } catch (e) {
      debugPrint('PaystackService initializePayment Error: $e');
      return PaystackInitializeResult(
        isSuccess: false,
        message: e.toString(),
      );
    }
  }

  /// Verifies a Paystack transaction status via the Supabase Edge Function
  Future<PaystackVerifyResult> verifyPayment(String reference) async {
    if (_client == null) {
      debugPrint('PaystackService: Supabase uninitialized, mock verified returned.');
      return PaystackVerifyResult(
        isSuccess: true,
        status: 'success',
        reference: reference,
        channel: 'card',
        message: 'Mock verification successful',
      );
    }

    try {
      final res = await _client.functions.invoke(
        'paystack-checkout',
        body: {
          'action': 'verify',
          'reference': reference,
        },
      );

      final data = res.data is Map ? (res.data as Map<String, dynamic>) : <String, dynamic>{};

      if (res.status == 200 && data['isSuccess'] == true) {
        return PaystackVerifyResult(
          isSuccess: true,
          status: data['status'] as String? ?? 'success',
          reference: reference,
          ticket: data['ticket'] as Map<String, dynamic>?,
          listing: data['listing'] as Map<String, dynamic>?,
          message: 'Payment verified successfully.',
        );
      } else {
        return PaystackVerifyResult(
          isSuccess: false,
          status: data['status'] as String? ?? 'failed',
          reference: reference,
          message: data['message'] as String? ?? data['error'] as String? ?? 'Verification failed.',
        );
      }
    } catch (e) {
      debugPrint('PaystackService verifyPayment Error: $e');
      return PaystackVerifyResult(
        isSuccess: false,
        status: 'error',
        reference: reference,
        message: e.toString(),
      );
    }
  }
}
