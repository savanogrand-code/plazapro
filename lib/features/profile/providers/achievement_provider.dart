import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../auth/providers/auth_provider.dart';

final userAchievementsProvider = FutureProvider<List<String>>((ref) async {
  final user = ref.watch(authUserProvider).value;
  if (user == null) return [];

  final supabase = Supabase.instance.client;
  final response = await supabase
      .from('user_achievements')
      .select('badge_id')
      .eq('user_id', user.id);

  return (response as List).map((json) => json['badge_id'] as String).toList();
});

class AchievementController extends StateNotifier<AsyncValue<void>> {
  AchievementController(this._ref) : super(const AsyncValue.data(null));

  final Ref _ref;
  final _supabase = Supabase.instance.client;

  Future<void> awardBadge(String badgeId) async {
    final user = _ref.read(authUserProvider).value;
    if (user == null) return;

    try {
      await _supabase.from('user_achievements').upsert({
        'user_id': user.id,
        'badge_id': badgeId,
      }, onConflict: 'user_id, badge_id');
      
      _ref.invalidate(userAchievementsProvider);
    } catch (e) {
      // Ignore errors if it's already awarded or fails
    }
  }
}

final achievementControllerProvider = StateNotifierProvider<AchievementController, AsyncValue<void>>((ref) {
  return AchievementController(ref);
});
