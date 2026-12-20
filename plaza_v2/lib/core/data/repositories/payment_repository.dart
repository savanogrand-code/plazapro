import 'package:supabase_flutter/supabase_flutter.dart';

class CheckoutSession {
  CheckoutSession(this.url, this.reference);
  final String url, reference;
}

class PaymentResult {
  PaymentResult({required this.status, this.ticket, this.message});
  final String status; // success | pending | abandoned | failed
  final Map<String, dynamic>? ticket;
  final String? message;
  bool get ok => status == 'success';
}

/// Thin client for the `paystack-checkout` edge function. Prices are decided
/// on the server; the app only says what is being bought.
class PaymentRepository {
  PaymentRepository(this._db);
  final SupabaseClient _db;

  Future<CheckoutSession> start({required String purpose, required Map<String, dynamic> metadata, String? callbackUrl}) async {
    final res = await _db.functions.invoke('paystack-checkout', body: {
      'action': 'initialize',
      'purpose': purpose,
      'metadata': metadata,
      'callback_url': ?callbackUrl,
    });
    final data = Map<String, dynamic>.from(res.data as Map);
    if (data['authorization_url'] == null) throw Exception(data['error'] ?? 'Could not start payment');
    return CheckoutSession(data['authorization_url'] as String, data['reference'] as String);
  }

  Future<PaymentResult> verify(String reference) async {
    try {
      final res = await _db.functions.invoke('paystack-checkout', body: {'action': 'verify', 'reference': reference});
      final d = Map<String, dynamic>.from(res.data as Map);
      return PaymentResult(
        status: (d['status'] as String?) ?? (d['isSuccess'] == true ? 'success' : 'pending'),
        ticket: d['ticket'] == null ? null : Map<String, dynamic>.from(d['ticket'] as Map),
        message: d['message'] as String? ?? d['error'] as String?,
      );
    } on FunctionException catch (e) {
      final d = e.details is Map ? Map<String, dynamic>.from(e.details as Map) : const <String, dynamic>{};
      return PaymentResult(status: 'pending', message: d['error'] as String? ?? 'Not confirmed yet');
    }
  }
}
