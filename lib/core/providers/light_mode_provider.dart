import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _superLightModePrefKey = 'plaza_super_light_mode_enabled';

/// Manages Super Light / Data Saver mode across the entire app.
/// When enabled:
/// 1. Images are served in ultra-compressed eco format (q_auto:eco) with reduced dimensions.
/// 2. Map tiles use standard lightweight 256px raster tiles instead of 512px @2x Retina.
/// 3. Shimmer animations and blur backdrops are simplified to save GPU/CPU cycles.
/// 4. Memory image cache is clamped aggressively to avoid OOM on budget phones (2GB-3GB RAM).
class SuperLightModeNotifier extends StateNotifier<bool> {
  SuperLightModeNotifier() : super(false) {
    _loadState();
  }

  Future<void> _loadState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      state = prefs.getBool(_superLightModePrefKey) ?? false;
    } catch (_) {
      // Default to false
    }
  }

  Future<void> toggle() async {
    state = !state;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_superLightModePrefKey, state);
    } catch (_) {}
  }

  Future<void> setEnabled(bool enabled) async {
    if (state == enabled) return;
    state = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_superLightModePrefKey, state);
    } catch (_) {}
  }
}

final superLightModeProvider = StateNotifierProvider<SuperLightModeNotifier, bool>((ref) {
  return SuperLightModeNotifier();
});
