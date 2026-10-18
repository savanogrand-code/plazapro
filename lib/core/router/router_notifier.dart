import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/auth/providers/auth_provider.dart';

class RouterNotifier extends ChangeNotifier {
  final Ref _ref;
  bool _isAuthLoading = true;
  bool _isProfileLoading = false;
  User? get _currentSessionUser {
    try {
      return Supabase.instance.client.auth.currentUser;
    } catch (_) {
      return null;
    }
  }

  RouterNotifier(this._ref) {
    final currentSessionUser = _currentSessionUser;
    _isAuthLoading = currentSessionUser == null && _ref.read(authUserProvider).isLoading;
    _isProfileLoading = currentSessionUser != null &&
        _ref.read(userProfileProvider).isLoading &&
        _ref.read(userProfileProvider).value == null;

    _ref.listen(authUserProvider, (_, next) {
      final hasUser = next.value != null || _currentSessionUser != null;
      _isAuthLoading = next.isLoading && !hasUser;
      notifyListeners();
    });

    _ref.listen(userProfileProvider, (_, next) {
      _isProfileLoading = next.isLoading && next.value == null;
      notifyListeners();
    });
  }

  bool get isLoading => _isAuthLoading || _isProfileLoading;
}

final routerNotifierProvider = Provider<RouterNotifier>((ref) {
  return RouterNotifier(ref);
});
