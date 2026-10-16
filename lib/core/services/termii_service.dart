import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../constants/app_constants.dart';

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

  TermiiVerifyResult({
    required this.isVerified,
    this.phoneNumber,
    this.message,
  });
}

class TermiiService {
  static const String _baseUrl = 'https://api.ng.termii.com/api';
  static String get _apiKey => AppConstants.termiiApiKey;
  static String get _channel => AppConstants.termiiChannel;

  // Primary: N-Alert (Termii generic — carrier-whitelisted, bypasses DND)
  // Fallback: OE Alert (custom sender, may be silently dropped by some carriers)
  static String get defaultSenderId => AppConstants.termiiDefaultSenderId;
  static String get fallbackSenderId => AppConstants.termiiCustomSenderId;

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

  /// Sends a 6-digit OTP to the Nigerian phone number via SMS
  static Future<TermiiOtpResult> sendOtp(String rawPhoneNumber) async {
    final formattedPhone = formatNigerianPhoneNumber(rawPhoneNumber);

    // 1. Try Supabase Edge Function (Zero-Trust Server Execution)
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
        }
      }
    } catch (_) {
      // Fallback to client-side direct call if Edge Function not deployed
    }

    // 2. Direct HTTP Fallback
    final payload = {
      'api_key': _apiKey,
      'message_type': 'NUMERIC',
      'to': formattedPhone,
      'from': defaultSenderId,
      'channel': _channel, // 'dnd' bypasses Nigerian carrier DND filters
      'pin_attempts': 5,
      'pin_time_to_live': 10,
      'pin_length': 6,
      'pin_placeholder': '< 123456 >',
      'message_text': 'Your Plaza FULAFIA verification code is < 123456 >. Valid for 10 minutes. Do not share this code.',
    };

    try {
      var response = await http.post(
        Uri.parse('$_baseUrl/sms/otp/send'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      );

      var data = jsonDecode(response.body) as Map<String, dynamic>;
      debugPrint('Termii sendOtp response (${response.statusCode}): ${response.body}');

      // If primary sender (N-Alert) fails, retry once with OE Alert fallback
      if (response.statusCode != 200 && response.statusCode != 201 && payload['from'] != fallbackSenderId) {
        payload['from'] = fallbackSenderId;
        final retryRes = await http.post(
          Uri.parse('$_baseUrl/sms/otp/send'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(payload),
        );
        if (retryRes.statusCode == 200 || retryRes.statusCode == 201) {
          response = retryRes;
          data = jsonDecode(retryRes.body) as Map<String, dynamic>;
          debugPrint('Termii sendOtp retry with OE Alert succeeded: ${retryRes.body}');
        }
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        final pinId = data['pinId'] as String?;
        if (pinId != null) {
          return TermiiOtpResult(
            isSuccess: true,
            pinId: pinId,
            message: 'Verification code sent to $formattedPhone',
          );
        }
      }

      final errorMessage = data['message']?.toString() ?? 'Failed to deliver OTP code';
      return TermiiOtpResult(isSuccess: false, message: errorMessage);
    } catch (e) {
      debugPrint('Termii Exception: $e');
      return TermiiOtpResult(isSuccess: false, message: 'Network error communicating with SMS gateway: $e');
    }
  }

  /// Verifies a 6-digit OTP against Termii's PIN ID
  static Future<TermiiVerifyResult> verifyOtp({
    required String pinId,
    required String pin,
  }) async {
    // 1. Try Supabase Edge Function (Zero-Trust Server Execution)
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
        if (data['isVerified'] == true) {
          return TermiiVerifyResult(
            isVerified: true,
            phoneNumber: data['phoneNumber']?.toString(),
            message: data['message']?.toString() ?? 'Phone number verified successfully!',
          );
        }
      }
    } catch (_) {
      // Fallback to client-side direct call
    }

    // 2. Direct HTTP Fallback
    final payload = {
      'api_key': _apiKey,
      'pin_id': pinId,
      'pin': pin.trim(),
    };

    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/sms/otp/verify'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      );

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      debugPrint('Termii verifyOtp response (${response.statusCode}): ${response.body}');

      final isVerified = data['verified'] == true || data['verified'] == 'true';
      if (isVerified) {
        return TermiiVerifyResult(
          isVerified: true,
          phoneNumber: data['msisdn'] as String?,
          message: 'Phone number verified successfully!',
        );
      }

      final errorMsg = data['message']?.toString() ?? 'Invalid or expired verification code';
      return TermiiVerifyResult(isVerified: false, message: errorMsg);
    } catch (e) {
      debugPrint('Termii verify exception: $e');
      return TermiiVerifyResult(isVerified: false, message: 'Network error verifying code: $e');
    }
  }
}
