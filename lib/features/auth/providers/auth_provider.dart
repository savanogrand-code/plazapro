import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/user_profile.dart';
import '../repositories/auth_repository.dart';
import '../../../core/services/funnel_tracker.dart';
import '../../../core/services/resend_service.dart';

/// Provides the current Supabase Auth User
final authUserProvider = StreamProvider<User?>((ref) {
  final repository = ref.watch(authRepositoryProvider);
  return repository.authStateChanges.map((state) => state.session?.user);
});

/// Provides the current UserProfile based on the authenticated User.
/// Uses synchronous session check and local disk cache to avoid blocking UI on startup.
final userProfileProvider = FutureProvider<UserProfile?>((ref) async {
  final repository = ref.watch(authRepositoryProvider);
  final user = ref.watch(authUserProvider).value ?? repository.currentUser;
  if (user == null) {
    // Check if there's a cached profile for smooth splash transition
    return await repository.getCachedProfile();
  }

  return await repository.getProfile(user.id);
});

final userProfileByIdProvider = FutureProvider.family<UserProfile?, String>((ref, userId) async {
  final repository = ref.watch(authRepositoryProvider);
  return await repository.getProfile(userId);
});

/// Controller to handle Auth Actions
class AuthController extends StateNotifier<AsyncValue<void>> {
  final AuthRepository _repository;
  final Ref _ref;

  AuthController(this._repository, this._ref)
    : super(const AsyncValue.data(null));

  Future<void> signIn(String email, String password) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      await _repository.signInWithEmail(email: email, password: password);
      FunnelTracker.track('auth_completed', metadata: {'method': 'email_signin'});
    });
  }

  Future<void> signInWithGoogle() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      await _repository.signInWithGoogle();
      FunnelTracker.track('auth_completed', metadata: {'method': 'google'});
    });
  }

  Future<void> signUp(
    String email,
    String password,
    String fullName, {
    String? phoneNumber,
  }) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      await _repository.signUpWithEmail(
        email: email,
        password: password,
        fullName: fullName,
        phoneNumber: phoneNumber,
      );
      FunnelTracker.track('auth_completed', metadata: {'method': 'email_signup'});
      // Trigger Welcome Email in background
      try {
        ResendService.sendWelcomeEmail(
          toEmail: email,
          name: fullName,
          role: 'student',
        );
      } catch (_) {}
    });
  }

  Future<void> updateRole(
    String userId,
    String role, {
    String? fullName,
  }) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      await _repository.updateRole(userId, role, fullName: fullName);
      _ref.invalidate(userProfileProvider);

      // Trigger Welcome Email on role completion if email available
      try {
        final email = _repository.currentUser?.email;
        if (email != null && email.isNotEmpty) {
          final profile = await _repository.getCachedProfile(userId);
          final name = fullName ?? profile?.fullName ?? 'Student';
          ResendService.sendWelcomeEmail(
            toEmail: email,
            name: name,
            role: role,
          );
        }
      } catch (_) {}
    });
  }

  Future<void> signOut() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _repository.signOut());
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AsyncValue<void>>((ref) {
      final repository = ref.watch(authRepositoryProvider);
      return AuthController(repository, ref);
    });
