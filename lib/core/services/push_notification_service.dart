import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final pushNotificationServiceProvider = Provider<PushNotificationService>((ref) {
  try {
    return PushNotificationService(Supabase.instance.client);
  } catch (_) {
    return PushNotificationService(null);
  }
});

class PushNotificationResult {
  final bool isSuccess;
  final bool fcmSent;
  final bool fcmSimulated;
  final String? message;

  PushNotificationResult({
    required this.isSuccess,
    this.fcmSent = false,
    this.fcmSimulated = false,
    this.message,
  });
}

class PushNotificationService {
  final SupabaseClient? _client;

  PushNotificationService([this._client]);

  /// Dispatches a push notification to a specific user via the send-push Edge Function
  Future<PushNotificationResult> sendNotificationToUser({
    required String recipientId,
    required String title,
    required String body,
    String type = 'chat',
    Map<String, dynamic>? data,
  }) async {
    if (_client == null) {
      debugPrint('PushNotificationService: Supabase uninitialized, mock push simulated.');
      return PushNotificationResult(
        isSuccess: true,
        fcmSimulated: true,
        message: 'Mock push simulated',
      );
    }

    try {
      final res = await _client.functions.invoke(
        'send-push',
        body: {
          'action': 'send',
          'recipient_id': recipientId,
          'title': title,
          'body': body,
          'type': type,
          'data': ?data,
        },
      );

      final resData = res.data is Map ? (res.data as Map<String, dynamic>) : <String, dynamic>{};

      if (res.status == 200 && resData['success'] == true) {
        return PushNotificationResult(
          isSuccess: true,
          fcmSent: resData['fcm_sent'] == true,
          fcmSimulated: resData['fcm_simulated'] == true,
        );
      } else {
        return PushNotificationResult(
          isSuccess: false,
          message: resData['error'] as String? ?? 'Push delivery failed',
        );
      }
    } catch (e) {
      debugPrint('PushNotificationService sendNotificationToUser Error: $e');
      return PushNotificationResult(
        isSuccess: false,
        message: e.toString(),
      );
    }
  }

  /// Broadcasts an announcement notification to a targeted audience segment
  Future<PushNotificationResult> sendBroadcastNotification({
    required String title,
    required String body,
    String segment = 'all', // 'all', 'students', 'landlords', 'verified'
    String type = 'system',
    Map<String, dynamic>? data,
  }) async {
    if (_client == null) {
      debugPrint('PushNotificationService: Supabase uninitialized, mock broadcast simulated.');
      return PushNotificationResult(
        isSuccess: true,
        fcmSimulated: true,
        message: 'Mock broadcast simulated',
      );
    }

    try {
      final res = await _client.functions.invoke(
        'send-push',
        body: {
          'action': 'broadcast',
          'title': title,
          'body': body,
          'segment': segment,
          'type': type,
          'data': ?data,
        },
      );

      final resData = res.data is Map ? (res.data as Map<String, dynamic>) : <String, dynamic>{};

      if (res.status == 200 && resData['success'] == true) {
        return PushNotificationResult(
          isSuccess: true,
          fcmSent: (resData['fcm_devices'] as num?)?.toInt() != 0,
        );
      } else {
        return PushNotificationResult(
          isSuccess: false,
          message: resData['error'] as String? ?? 'Broadcast delivery failed',
        );
      }
    } catch (e) {
      debugPrint('PushNotificationService sendBroadcastNotification Error: $e');
      return PushNotificationResult(
        isSuccess: false,
        message: e.toString(),
      );
    }
  }
}
