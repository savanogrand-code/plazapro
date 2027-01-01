import 'dart:async';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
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
import 'seen.dart';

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
  if (id == null) return null;
  final me = await ref.watch(repoProvider).profile(id);
  if (me != null && ref.mounted) keepSeen('my.$id.face', me.face);
  return me;
});

/// My name and photo, also before the server has answered. For showing only: it has no phone number or other
/// private parts, so forms must use [myProfileProvider].
final myFaceProvider = Provider<Profile?>((ref) {
  final id = ref.watch(currentUserIdProvider);
  final now = ref.watch(myProfileProvider).value;
  if (id == null || now != null) return now;
  return seenRows('my.$id.face', Profile.fromJson)?.firstOrNull;
});

final profileProvider = FutureProvider.family<Profile?, String>((ref, id) => ref.watch(repoProvider).profile(id));

Set<String> _favoriteKeys(Object? rows) => {for (final r in rows as List) Favorite.fromJson(r as Map<String, dynamic>).key};

/// Saved-listing keys (`housing:<id>`), toggled optimistically.
class FavoritesNotifier extends AsyncNotifier<Set<String>> with SeenFirst {
  @override
  FutureOr<Set<String>> build() {
    final me = ref.watch(currentUserIdProvider);
    return me == null ? const {} : seenFirst('my.$me.saved', ref.watch(repoProvider).favorites, _favoriteKeys);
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
/// Lodges and items together, newest first.
List<Listing> _bothKinds(Object? json) {
  Iterable<Map<String, dynamic>> rows(String kind) => ((json as Map)[kind] as List).cast<Map<String, dynamic>>();
  return <Listing>[...rows('housing').map(HousingListing.fromJson), ...rows('market').map(MarketItem.fromJson)]
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
}

AsyncNotifierProvider<SeenNotifier<List<Listing>>, List<Listing>> _myPosts(String name, Future<Object?> Function(PlazaRepository) ask) =>
    AsyncNotifierProvider(() => SeenNotifier((ref, first) {
          final me = ref.watch(currentUserIdProvider);
          final repo = ref.watch(repoProvider);
          return me == null ? const [] : first('my.$me.$name', () => ask(repo), _bothKinds);
        }));

final savedListingsProvider = _myPosts('savedposts', (repo) => repo.favoriteListings());
final myListingsProvider = _myPosts('posts', (repo) => repo.myListings());

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeModeSetting>(ThemeModeNotifier.new);
enum ThemeModeSetting { system, light, dark }

class ThemeModeNotifier extends Notifier<ThemeModeSetting> {
  @override
  ThemeModeSetting build() => ThemeModeSetting.system;
  void set(ThemeModeSetting m) => state = m;
}

/// People I blocked. Their posts stay out of my lists; the server stops messages both ways.
final blockedProvider = AsyncNotifierProvider<SeenNotifier<Set<String>>, Set<String>>(() => SeenNotifier((ref, first) {
      final me = ref.watch(currentUserIdProvider);
      if (me == null) return const {};
      return first('my.$me.blocked', ref.watch(repoProvider).blocked, (rows) => {for (final r in rows as List) (r as Map)['blocked_id'] as String})
          .onError((_, _) => const {}); // offline: the server still stops messages
    }));

/// A list without the posts of people I blocked.
Future<List<T>> withoutBlocked<T>(Ref ref, Future<List<T>> Function() load, String? Function(T) owner) async {
  final asked = askNow(load); // together, not one after the other
  final gone = await ref.watch(blockedProvider.future);
  final all = await asked;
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

/// market, housing, roommates, events, services, food, study. One that isn't in the map is open.
/// Asked again when someone comes back to the app, so a part that has just opened shows up by itself.
final sectionsProvider = AsyncNotifierProvider<SeenNotifier<Map<String, SectionInfo>>, Map<String, SectionInfo>>(() => SeenNotifier((ref, first) {
      final me = ref.watch(currentUserIdProvider);
      final campus = ref.watch(campusProvider.select((c) => c.id));
      final db = ref.watch(supabaseProvider);
      final asked = DateTime.now();
      final back = AppLifecycleListener(onResume: () => DateTime.now().difference(asked).inMinutes >= 1 ? ref.invalidateSelf() : null);
      ref.onDispose(back.dispose);
      return first(
        '${me == null ? '' : 'my.$me.'}sections.$campus',
        () => db.rpc('my_sections', params: {'p_campus': campus}),
        (rows) => {for (final r in (rows as List).cast<Map<String, dynamic>>()) r['section'] as String: SectionInfo.fromJson(r)},
      ).onError((_, _) => const {}); // offline, or a server without sections yet: the database still decides
    }));

/// Messages waiting in each chat. Every new message makes or changes an alert, so the open alerts say when to look again.
final unreadChatsProvider = FutureProvider<Map<String, int>>((ref) {
  if (ref.watch(currentUserIdProvider) == null) return const {};
  ref.watch(notificationsProvider.select((n) => [for (final x in n.value ?? const <PlazaNotification>[]) if (x.type == 'chat' && !x.isRead) '${x.id}${x.createdAt}'].join()));
  return ref.watch(repoProvider).unreadByChat();
});
final unreadMessagesProvider = Provider<int>((ref) => (ref.watch(unreadChatsProvider).value ?? const {}).values.fold(0, (a, b) => a + b));
