import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/user_profile.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  try {
    return AuthRepository(Supabase.instance.client);
  } catch (_) {
    return AuthRepository();
  }
});

class AuthRepository {
  final SupabaseClient? _client;
  static const String _cachedProfileKeyPrefix = 'plaza_cached_profile_';
  static const String _lastActiveUserIdKey = 'plaza_last_active_user_id';

  AuthRepository([this._client]);

  SupabaseClient get _safeClient {
    if (_client == null) {
      throw StateError('Supabase is not initialized');
    }
    return _client;
  }

  Stream<AuthState> get authStateChanges =>
      _client?.auth.onAuthStateChange ?? const Stream.empty();

  User? get currentUser => _client?.auth.currentUser;

  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) async {
    return await _safeClient.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
    String? phoneNumber,
  }) async {
    final metadata = <String, dynamic>{
      'full_name': fullName,
    };
    if (phoneNumber != null && phoneNumber.trim().isNotEmpty) {
      metadata['phone_number'] = phoneNumber.trim();
    }
    return await _safeClient.auth.signUp(
      email: email,
      password: password,
      data: metadata,
    );
  }

  Future<bool> signInWithGoogle() async {
    String? redirectUrl;
    if (kIsWeb) {
      final origin = Uri.base.origin;
      if (origin.contains('plazapro.shop')) {
        redirectUrl = 'https://app.plazapro.shop';
      } else {
        redirectUrl = origin;
      }
    } else {
      redirectUrl = 'io.supabase.plazapro://login-callback/';
    }

    return await _safeClient.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: redirectUrl,
    );
  }

  Future<void> signOut() async {
    try {
      await clearCachedProfile();
    } catch (_) {}
    await _safeClient.auth.signOut();
  }

  /// Retrieves cached UserProfile synchronously from local disk if available
  Future<UserProfile?> getCachedProfile([String? userId]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final targetId = userId ?? prefs.getString(_lastActiveUserIdKey) ?? currentUser?.id;
      if (targetId == null) return null;

      final jsonStr = prefs.getString('$_cachedProfileKeyPrefix$targetId');
      if (jsonStr != null && jsonStr.isNotEmpty) {
        final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
        return UserProfile.fromJson(decoded);
      }
    } catch (e) {
      debugPrint('Error loading cached profile: $e');
    }
    return null;
  }

  /// Persists UserProfile locally to disk for instant next-time rendering
  Future<void> cacheProfile(UserProfile profile) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_cachedProfileKeyPrefix${profile.id}', jsonEncode(profile.toJson()));
      await prefs.setString(_lastActiveUserIdKey, profile.id);
    } catch (e) {
      debugPrint('Error saving cached profile: $e');
    }
  }

  /// Clears cached profile from disk on logout
  Future<void> clearCachedProfile([String? userId]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final targetId = userId ?? prefs.getString(_lastActiveUserIdKey) ?? currentUser?.id;
      if (targetId != null) {
        await prefs.remove('$_cachedProfileKeyPrefix$targetId');
      }
      await prefs.remove(_lastActiveUserIdKey);
    } catch (_) {}
  }

  /// Fetches UserProfile with Stale-While-Revalidate: saves to cache and falls back to cache on failure
  Future<UserProfile?> getProfile(String userId) async {
    if (_client == null) return null;
    try {
      final response = await _client
          .rpc('get_my_profile') // private columns are readable only this way
          .maybeSingle();

      if (response != null) {
        final profile = UserProfile.fromJson(response);
        // Persist to local disk cache in background
        cacheProfile(profile);
        return profile;
      } else {
        // Auto-provision profile for OAuth / Google sign-in users if database row doesn't exist yet
        final user = _client.auth.currentUser;
        if (user != null && user.id == userId) {
          final metadata = user.userMetadata ?? {};
          final fullName = metadata['full_name'] as String? ??
              metadata['name'] as String? ??
              user.email?.split('@').first ??
              'Campus Member';
          final avatarUrl = metadata['avatar_url'] as String? ??
              metadata['picture'] as String?;
          final phone = metadata['phone_number'] as String? ?? user.phone;

          final newProfileMap = <String, dynamic>{
            'id': userId,
            'email': user.email,
            'full_name': fullName,
            'avatar_url': avatarUrl,
            'phone_number': phone,
            'role': 'student',
            'verification_status': 'unverified',
            'campus_points': 0,
            'campus_id': 'fulafia',
            'created_at': DateTime.now().toIso8601String(),
          };

          try {
            await _client.from('profiles').upsert(newProfileMap);
            final provisionedProfile = UserProfile.fromJson(newProfileMap);
            cacheProfile(provisionedProfile);
            return provisionedProfile;
          } catch (e) {
            debugPrint('Auto-provisioning profile failed: $e');
            final fallbackProfile = UserProfile.fromJson(newProfileMap);
            return fallbackProfile;
          }
        }
      }
    } catch (e) {
      debugPrint('getProfile network error (using cached profile fallback): $e');
      // If network fails or times out, return locally cached profile
      final cached = await getCachedProfile(userId);
      if (cached != null) return cached;
    }
    return null;
  }

  Future<void> updateRole(
    String userId,
    String role, {
    String? fullName,
  }) async {
    final metadata = _client?.auth.currentUser?.userMetadata;
    final metadataPhone = metadata?['phone_number'] as String?;

    final updates = <String, dynamic>{
      'id': userId,
      'role': role,
      'updated_at': DateTime.now().toIso8601String(),
    };
    if (fullName != null && fullName.isNotEmpty) {
      updates['full_name'] = fullName;
    }
    if (metadataPhone != null && metadataPhone.isNotEmpty) {
      updates['phone_number'] = metadataPhone;
    }

    try {
      final client = _safeClient;
      final existing = await client
          .from('profiles')
          .select('id')
          .eq('id', userId)
          .maybeSingle();
      if (existing != null) {
        await client.from('profiles').update(updates).eq('id', userId);
      } else {
        await client.from('profiles').insert(updates);
      }
      // Warm up disk cache with updated profile
      await getProfile(userId);
    } catch (e) {
      debugPrint('updateRole error: $e');
      rethrow;
    }
  }

  Future<void> updateProfile({
    required String userId,
    String? fullName,
    String? phoneNumber,
    String? avatarUrl,
    String? userType,
    String? department,
    String? faculty,
    String? level,
  }) async {
    final updates = <String, dynamic>{};
    if (fullName != null) updates['full_name'] = fullName;
    if (phoneNumber != null) updates['phone_number'] = phoneNumber;
    if (avatarUrl != null) updates['avatar_url'] = avatarUrl;
    if (userType != null) updates['user_type'] = userType;
    if (department != null) updates['department'] = department;
    if (faculty != null) updates['faculty'] = faculty;
    if (level != null) updates['level'] = level;

    try {
      final client = _safeClient;
      final existing = await client
          .from('profiles')
          .select('id')
          .eq('id', userId)
          .maybeSingle();
      if (existing != null) {
        await client.from('profiles').update(updates).eq('id', userId);
      } else {
        await client.from('profiles').insert(updates);
      }
    } on PostgrestException catch (e) {
      debugPrint('SUPABASE ERROR: ${e.message}');
      debugPrint('SUPABASE DETAILS: ${e.details}');
      debugPrint('SUPABASE HINT: ${e.hint}');
      rethrow;
    } catch (e) {
      debugPrint('UNKNOWN ERROR: $e');
      rethrow;
    }
  }
}
