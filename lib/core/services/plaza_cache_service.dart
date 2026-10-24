import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Plaza Design System — Unified Local Cache & Offline Engine
///
/// Provides TTL (Time-To-Live) expiration, Stale-While-Revalidate fallback,
/// offline resilience for Nigerian university campuses, and storage calculation.
class PlazaCacheService {
  static const String _keyPrefix = 'plaza_cache_v1_';
  static const Duration defaultTTL = Duration(minutes: 30);

  /// Saves JSON-encodable data with an optional TTL
  static Future<bool> set<T>(
    String key,
    T data, {
    Duration ttl = defaultTTL,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final envelope = {
        'cached_at': DateTime.now().millisecondsSinceEpoch,
        'ttl_seconds': ttl.inSeconds,
        'payload': data,
      };
      return await prefs.setString('$_keyPrefix$key', jsonEncode(envelope));
    } catch (e) {
      debugPrint('PlazaCacheService.set error for key "$key": $e');
      return false;
    }
  }

  /// Retrieves cached object. If [allowStale] is true, returns data even if TTL expired.
  static Future<T?> get<T>(
    String key, {
    T Function(dynamic json)? parser,
    bool allowStale = true,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_keyPrefix$key');
      if (raw == null || raw.isEmpty) return null;

      final Map<String, dynamic> envelope = jsonDecode(raw) as Map<String, dynamic>;
      final cachedAtMs = envelope['cached_at'] as int? ?? 0;
      final ttlSeconds = envelope['ttl_seconds'] as int? ?? 0;
      final payload = envelope['payload'];

      if (payload == null) return null;

      final cachedAt = DateTime.fromMillisecondsSinceEpoch(cachedAtMs);
      final isExpired = ttlSeconds > 0 &&
          DateTime.now().difference(cachedAt).inSeconds > ttlSeconds;

      if (isExpired && !allowStale) {
        return null;
      }

      if (parser != null) {
        return parser(payload);
      }

      return payload as T?;
    } catch (e) {
      debugPrint('PlazaCacheService.get error for key "$key": $e');
      return null;
    }
  }

  /// Retrieves a cached list and deserializes items via [itemParser]
  static Future<List<I>?> getList<I>(
    String key, {
    required I Function(Map<String, dynamic> json) itemParser,
    bool allowStale = true,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_keyPrefix$key');
      if (raw == null || raw.isEmpty) return null;

      final Map<String, dynamic> envelope = jsonDecode(raw) as Map<String, dynamic>;
      final cachedAtMs = envelope['cached_at'] as int? ?? 0;
      final ttlSeconds = envelope['ttl_seconds'] as int? ?? 0;
      final payload = envelope['payload'];

      if (payload is! List) return null;

      final cachedAt = DateTime.fromMillisecondsSinceEpoch(cachedAtMs);
      final isExpired = ttlSeconds > 0 &&
          DateTime.now().difference(cachedAt).inSeconds > ttlSeconds;

      if (isExpired && !allowStale) {
        return null;
      }

      return payload
          .map((item) => itemParser(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('PlazaCacheService.getList error for key "$key": $e');
      return null;
    }
  }

  /// Checks if a cache entry is currently fresh (within TTL)
  static Future<bool> isFresh(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_keyPrefix$key');
      if (raw == null || raw.isEmpty) return false;

      final Map<String, dynamic> envelope = jsonDecode(raw) as Map<String, dynamic>;
      final cachedAtMs = envelope['cached_at'] as int? ?? 0;
      final ttlSeconds = envelope['ttl_seconds'] as int? ?? 0;
      if (ttlSeconds <= 0) return true;

      final cachedAt = DateTime.fromMillisecondsSinceEpoch(cachedAtMs);
      return DateTime.now().difference(cachedAt).inSeconds <= ttlSeconds;
    } catch (_) {
      return false;
    }
  }

  /// Returns human-readable age of cached entry (e.g., 'Just now', '12m ago')
  static Future<String?> getAgeLabel(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_keyPrefix$key');
      if (raw == null || raw.isEmpty) return null;

      final Map<String, dynamic> envelope = jsonDecode(raw) as Map<String, dynamic>;
      final cachedAtMs = envelope['cached_at'] as int? ?? 0;
      final cachedAt = DateTime.fromMillisecondsSinceEpoch(cachedAtMs);
      final diff = DateTime.now().difference(cachedAt);

      if (diff.inMinutes < 1) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      return '${diff.inDays}d ago';
    } catch (_) {
      return null;
    }
  }

  /// Removes a single cached entry
  static Future<bool> remove(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.remove('$_keyPrefix$key');
    } catch (_) {
      return false;
    }
  }

  /// Clears all keys belonging to a module prefix (e.g. 'housing_', 'food_')
  static Future<int> clearModule(String modulePrefix) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final allKeys = prefs.getKeys();
      int count = 0;
      for (final k in allKeys) {
        if (k.startsWith('$_keyPrefix$modulePrefix')) {
          await prefs.remove(k);
          count++;
        }
      }
      return count;
    } catch (_) {
      return 0;
    }
  }

  /// Clears all Plaza cache entries
  static Future<int> clearAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final allKeys = prefs.getKeys();
      int count = 0;
      for (final k in allKeys) {
        if (k.startsWith(_keyPrefix)) {
          await prefs.remove(k);
          count++;
        }
      }
      return count;
    } catch (_) {
      return 0;
    }
  }

  /// Calculates total size of cached data in bytes
  static Future<int> getTotalCacheSizeBytes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final allKeys = prefs.getKeys();
      int totalBytes = 0;
      for (final k in allKeys) {
        if (k.startsWith(_keyPrefix)) {
          final val = prefs.getString(k);
          if (val != null) {
            totalBytes += val.length;
          }
        }
      }
      return totalBytes;
    } catch (_) {
      return 0;
    }
  }

  /// Returns a human-formatted storage size (e.g. '4.2 MB', '850 KB')
  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
