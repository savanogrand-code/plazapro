import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../auth/providers/auth_provider.dart';

final userAchievementsByIdProvider = FutureProvider.family<List<String>, String>((ref, userId) async {
  if (userId.isEmpty) return [];
  try {
    final supabase = Supabase.instance.client;
    final response = await supabase
        .from('user_achievements')
        .select('badge_id')
        .eq('user_id', userId);

    return (response as List).map((json) => json['badge_id'] as String).toList();
  } catch (_) {
    return [];
  }
});

final userAchievementsProvider = FutureProvider<List<String>>((ref) async {
  final user = ref.watch(authUserProvider).value;
  if (user == null) return [];
  return ref.watch(userAchievementsByIdProvider(user.id).future);
});

class AchievementController extends StateNotifier<AsyncValue<void>> {
  AchievementController(this._ref) : super(const AsyncValue.data(null));

  final Ref _ref;
  final _supabase = Supabase.instance.client;

  Future<bool> awardBadge(String badgeId, {String? targetUserId}) async {
    final uid = targetUserId ?? _ref.read(authUserProvider).value?.id;
    if (uid == null) return false;

    try {
      await _supabase.from('user_achievements').upsert({
        'user_id': uid,
        'badge_id': badgeId,
      }, onConflict: 'user_id, badge_id');

      _ref.invalidate(userAchievementsByIdProvider(uid));
      _ref.invalidate(userAchievementsProvider);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> revokeBadge(String badgeId, {String? targetUserId}) async {
    final uid = targetUserId ?? _ref.read(authUserProvider).value?.id;
    if (uid == null) return false;

    try {
      await _supabase
          .from('user_achievements')
          .delete()
          .eq('user_id', uid)
          .eq('badge_id', badgeId);

      _ref.invalidate(userAchievementsByIdProvider(uid));
      _ref.invalidate(userAchievementsProvider);
      return true;
    } catch (_) {
      return false;
    }
  }
}

final achievementControllerProvider = StateNotifierProvider<AchievementController, AsyncValue<void>>((ref) {
  return AchievementController(ref);
});
