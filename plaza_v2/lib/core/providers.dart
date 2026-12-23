import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'campus.dart';
import 'data/models/models.dart';
import 'data/repositories/plaza_repository.dart';
import 'data/repositories/social_repository.dart';
import 'data/repositories/payment_repository.dart';
import 'data/repositories/notification_repository.dart';
import 'data/models/notification.dart';
import 'data/models/post_check.dart';

final supabaseProvider = Provider<SupabaseClient>((_) => Supabase.instance.client);
final repoProvider = Provider((ref) => PlazaRepository(ref.watch(supabaseProvider), ref.watch(campusProvider.select((c) => c.id))));

final socialRepoProvider = Provider((ref) => SocialRepository(ref.watch(supabaseProvider), ref.watch(campusProvider.select((c) => c.id))));

final paymentRepoProvider = Provider((ref) => PaymentRepository(ref.watch(supabaseProvider)));

final authStateProvider = StreamProvider<AuthState>((ref) => ref.watch(supabaseProvider).auth.onAuthStateChange);

final currentUserIdProvider = Provider<String?>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(supabaseProvider).auth.currentUser?.id;
});

final myProfileProvider = FutureProvider<Profile?>((ref) async {
  final id = ref.watch(currentUserIdProvider);
  return id == null ? null : ref.watch(repoProvider).profile(id);
});

final profileProvider = FutureProvider.family<Profile?, String>((ref, id) => ref.watch(repoProvider).profile(id));

/// Saved-listing keys (`housing:<id>`), toggled optimistically.
class FavoritesNotifier extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() {
    ref.watch(currentUserIdProvider);
    return ref.watch(repoProvider).favoriteKeys();
  }

  Future<void> toggle(Listing l) async {
    final key = '${l.kind.name}:${l.id}';
    final current = state.value ?? {};
    final on = !current.contains(key);
    state = AsyncData(on ? {...current, key} : ({...current}..remove(key)));
    try {
      await ref.read(repoProvider).setFavorite(l, on);
      ref.invalidate(savedListingsProvider);
    } catch (_) {
      state = AsyncData(current); // roll back
      rethrow;
    }
  }
}

final favoritesProvider = AsyncNotifierProvider<FavoritesNotifier, Set<String>>(FavoritesNotifier.new);
final savedListingsProvider = FutureProvider((ref) => ref.watch(repoProvider).favoriteListings());
final myListingsProvider = FutureProvider((ref) => ref.watch(repoProvider).myListings());

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeModeSetting>(ThemeModeNotifier.new);
enum ThemeModeSetting { system, light, dark }

class ThemeModeNotifier extends Notifier<ThemeModeSetting> {
  @override
  ThemeModeSetting build() => ThemeModeSetting.system;
  void set(ThemeModeSetting m) => state = m;
}

/// People I blocked. Their posts stay out of my lists; the server stops messages both ways.
final blockedProvider = FutureProvider<Set<String>>((ref) async {
  ref.watch(currentUserIdProvider);
  try {
    return await ref.watch(repoProvider).blockedIds();
  } catch (_) {
    return const {}; // offline: the server still stops messages
  }
});

/// A list without the posts of people I blocked.
Future<List<T>> withoutBlocked<T>(Ref ref, Future<List<T>> Function() load, String? Function(T) owner) async {
  final gone = await ref.watch(blockedProvider.future);
  final all = await load();
  return gone.isEmpty ? all : all.where((x) => !gone.contains(owner(x))).toList();
}

/// My posts that Plaza wants to know about.
final postChecksProvider = FutureProvider<List<PostCheck>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(repoProvider).postChecks();
});

final myKycProvider = FutureProvider<KycSubmission?>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(repoProvider).myKyc();
});

/// The profile says who is verified, because only an admin's decision can change that.
/// The user's own check says the rest.
final verificationStateProvider = Provider<VerificationState>((ref) {
  final p = ref.watch(myProfileProvider).value;
  final k = ref.watch(myKycProvider).value;
  if (p?.isVerified == true || {'approved', 'verified'}.contains(p?.verificationStatus)) return VerificationState.verified;
  final s = k?.status ?? p?.verificationStatus;
  return switch (s) {
    'approved' || 'verified' || 'pending' => VerificationState.pending,
    'rejected' => VerificationState.rejected,
    _ => VerificationState.unverified,
  };
});

final notificationRepoProvider = Provider((ref) => NotificationRepository(ref.watch(supabaseProvider)));

/// Live inbox, newest first. Re-subscribes when the user changes.
final notificationsProvider = StreamProvider<List<PlazaNotification>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(notificationRepoProvider).watch().map((l) => l.reversed.toList());
});

final unreadCountProvider = Provider<int>(
    (ref) => ref.watch(notificationsProvider).value?.where((n) => !n.isRead).length ?? 0);

/// What an admin decided about one part of Plaza on this campus, for this person.
/// The database enforces it; this only lets the app say so before someone fills in a form.
class SectionInfo {
  const SectionInfo({this.status = 'on', this.canSee = true, this.canPost = true, this.hint, this.message, this.fee});
  factory SectionInfo.fromJson(Map<String, dynamic> j) => SectionInfo(
        status: j['status'] as String? ?? 'on',
        canSee: j['can_see'] as bool? ?? true,
        canPost: j['can_post'] as bool? ?? true,
        hint: j['hint'] as String?,
        message: j['message'] as String?,
        fee: (j['fee'] as num?)?.toInt(),
      );
  final String status; // on | soon | testers | off
  final bool canSee, canPost;
  final String? hint, message;

  /// Naira for one post.
  final int? fee;
  bool get needsVerification => hint == 'need_hosts' || hint == 'need_verified';
}

/// market, housing, roommates, events, services, food. One that isn't in the map is open.
final sectionsProvider = FutureProvider<Map<String, SectionInfo>>((ref) async {
  ref.watch(currentUserIdProvider);
  final campus = ref.watch(campusProvider.select((c) => c.id));
  try {
    final rows = await ref.watch(supabaseProvider).rpc('my_sections', params: {'p_campus': campus}) as List;
    return {for (final r in rows.cast<Map<String, dynamic>>()) r['section'] as String: SectionInfo.fromJson(r)};
  } catch (_) {
    return const {}; // offline, or a server without sections yet: the database still decides
  }
});
