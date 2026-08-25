import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/user_profile.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(Supabase.instance.client);
});

class AuthRepository {
  final SupabaseClient _client;

  AuthRepository(this._client);

  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  User? get currentUser => _client.auth.currentUser;

  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) async {
    return await _client.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
  }) async {
    return await _client.auth.signUp(
      email: email,
      password: password,
      data: {'full_name': fullName},
    );
  }

  Future<bool> signInWithGoogle() async {
    return await _client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: kIsWeb ? null : 'io.supabase.plazapro://login-callback/',
    );
  }

  Future<void> signOut() async {
    await _client.auth.signOut();
  }

  Future<UserProfile?> getProfile(String userId) async {
    final response = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();

    if (response == null) return null;
    return UserProfile.fromJson(response);
  }

  Future<void> updateRole(
    String userId,
    String role, {
    String? fullName,
  }) async {
    final updates = {'id': userId, 'role': role};
    if (fullName != null) {
      updates['full_name'] = fullName;
    }

    try {
      final existing = await _client
          .from('profiles')
          .select('id')
          .eq('id', userId)
          .maybeSingle();
      if (existing != null) {
        await _client.from('profiles').update(updates).eq('id', userId);
      } else {
        await _client.from('profiles').insert(updates);
      }
    } catch (e) {
      debugPrint('updateRole error: $e');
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
      final existing = await _client
          .from('profiles')
          .select('id')
          .eq('id', userId)
          .maybeSingle();
      if (existing != null) {
        await _client.from('profiles').update(updates).eq('id', userId);
      } else {
        await _client.from('profiles').insert(updates);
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
