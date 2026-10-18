import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TermiiOtpResult {
  final bool isSuccess;
  final String? pinId;
  final String? message;

  TermiiOtpResult({
    required this.isSuccess,
    this.pinId,
    this.message,
  });
}

class TermiiVerifyResult {
  final bool isVerified;
  final String? phoneNumber;
  final String? message;
  final String? tokenHash;
  final String? email;

  TermiiVerifyResult({
    required this.isVerified,
    this.phoneNumber,
    this.message,
    this.tokenHash,
    this.email,
  });
}

class TermiiService {
  /// Normalizes any Nigerian phone format (e.g. 08123456789, +2348123456789) to 2348123456789
  static String formatNigerianPhoneNumber(String phone) {
    String cleaned = phone.replaceAll(RegExp(r'[\s\-\+\(\)]'), '');
    if (cleaned.startsWith('0') && cleaned.length == 11) {
      cleaned = '234${cleaned.substring(1)}';
    } else if (cleaned.startsWith('234') && cleaned.length == 13) {
      // Already correct
    } else if (cleaned.length == 10) {
      cleaned = '234$cleaned';
    }
    return cleaned;
  }

  /// Sends a 6-digit OTP to the Nigerian phone number via SMS through Supabase Edge Function
  static Future<TermiiOtpResult> sendOtp(String rawPhoneNumber) async {
    final formattedPhone = formatNigerianPhoneNumber(rawPhoneNumber);

    try {
      final res = await Supabase.instance.client.functions.invoke(
        'send-sms',
        body: {
          'action': 'send',
          'phone': formattedPhone,
        },
      );
      if (res.status == 200 && res.data is Map) {
        final data = res.data as Map;
        if (data['isSuccess'] == true) {
          return TermiiOtpResult(
            isSuccess: true,
            pinId: data['pinId']?.toString(),
            message: data['message']?.toString() ?? 'Verification code sent to $formattedPhone',
          );
        } else {
          return TermiiOtpResult(
            isSuccess: false,
            message: data['message']?.toString() ?? 'Failed to deliver OTP code',
          );
        }
      }
      return TermiiOtpResult(
        isSuccess: false,
        message: 'SMS verification gateway temporarily unavailable. Please try again.',
      );
    } catch (e) {
      debugPrint('TermiiService Edge Function error: $e');
      return TermiiOtpResult(
        isSuccess: false,
        message: 'Could not contact SMS service. Please check your internet connection.',
      );
    }
  }

  /// Verifies a 6-digit OTP against Termii via Supabase Edge Function with secure token exchange
  static Future<TermiiVerifyResult> verifyOtp({
    required String pinId,
    required String pin,
  }) async {
    try {
      final res = await Supabase.instance.client.functions.invoke(
        'send-sms',
        body: {
          'action': 'verify',
          'pinId': pinId,
          'pin': pin.trim(),
        },
      );
      if (res.status == 200 && res.data is Map) {
        final data = res.data as Map;
        final isVerified = data['isVerified'] == true;
        return TermiiVerifyResult(
          isVerified: isVerified,
          phoneNumber: data['phoneNumber']?.toString(),
          tokenHash: data['tokenHash']?.toString(),
          email: data['email']?.toString(),
          message: data['message']?.toString() ??
              (isVerified ? 'Phone number verified successfully!' : 'Invalid code'),
        );
      }
      return TermiiVerifyResult(
        isVerified: false,
        message: 'Verification service error. Please try again.',
      );
    } catch (e) {
      debugPrint('TermiiService verify error: $e');
      return TermiiVerifyResult(
        isVerified: false,
        message: 'Network error verifying code: $e',
      );
    }
  }
}
