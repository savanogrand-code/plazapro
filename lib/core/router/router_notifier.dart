import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/providers/auth_provider.dart';

class RouterNotifier extends ChangeNotifier {
  final Ref _ref;
  bool _isAuthLoading = true;
  bool _isProfileLoading = true;

  RouterNotifier(this._ref) {
    _isAuthLoading = _ref.read(authUserProvider).isLoading;
    _isProfileLoading = _ref.read(userProfileProvider).isLoading;

    _ref.listen(authUserProvider, (_, next) {
      _isAuthLoading = next.isLoading;
      notifyListeners();
    });

    _ref.listen(userProfileProvider, (_, next) {
      _isProfileLoading = next.isLoading;
      notifyListeners();
    });
  }

  bool get isLoading => _isAuthLoading || _isProfileLoading;
}

final routerNotifierProvider = Provider<RouterNotifier>((ref) {
  return RouterNotifier(ref);
});
