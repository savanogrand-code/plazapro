import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Fire-and-forget conversion funnel tracker for Plaza.
/// Never throws or blocks UI interactions.
class FunnelTracker {
  FunnelTracker._();

  static final String _sessionId = _generateSessionId();

  static String _generateSessionId() {
    final rng = Random.secure();
    final bytes = List<int>.generate(8, (_) => rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static String get sessionId => _sessionId;

  /// Logs a conversion funnel event to `public.funnel_events`.
  static Future<void> track(
    String eventName, {
    String source = 'app',
    String? listingId,
    String? listingType,
    Map<String, dynamic>? metadata,
  }) async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser?.id;

      await client.from('funnel_events').insert({
        'session_id': _sessionId,
        'user_id': userId,
        'event_name': eventName,
        'source': source,
        if (listingId != null) 'listing_id': listingId,
        if (listingType != null) 'listing_type': listingType,
        'metadata': metadata ?? const <String, dynamic>{},
      });
    } catch (e) {
      debugPrint('FunnelTracker($eventName) skipped: $e');
    }
  }
}
