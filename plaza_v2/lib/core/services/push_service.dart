import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../firebase_options.dart';
import '../config/env.dart';
import '../providers.dart';
import '../router/router.dart';

/// Firebase Cloud Messaging glue.
///
/// Server side, every row inserted into `notifications` is pushed by the
/// `send-push` function. Here we only: ask permission, register this
/// device's token for the signed-in user, and route taps.
class PushService {
  PushService(this._db, this._openRoute);
  final SupabaseClient _db;
  final void Function(String route) _openRoute;

  bool _ready = false;
  String? _token;
  final _subs = <StreamSubscription>[];

  static bool get supported =>
      !Env.lite &&
      (kIsWeb ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          (defaultTargetPlatform == TargetPlatform.android && Env.fcmAndroidAppId.isNotEmpty));

  Future<void> _init() async {
    if (_ready || !supported) return;
    if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    final m = FirebaseMessaging.instance;
    // Foreground: the in-app inbox (Realtime) already shows it; just keep the
    // OS banner on iOS so it isn't silently dropped.
    await m.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
    _subs.add(FirebaseMessaging.onMessageOpenedApp.listen(_handleTap));
    // Registration tokens (not the newer FID scheme, which is off by default on
    // mobile and needs a different server send target). send-push uses tokens.
    // ignore: deprecated_member_use
    _subs.add(m.onTokenRefresh.listen(_save));
    final initial = await m.getInitialMessage(); // app launched from a push
    if (initial != null) _handleTap(initial);
    _ready = true;
  }

  void _handleTap(RemoteMessage msg) {
    final route = msg.data['route'];
    if (route is String && route.startsWith('/')) _openRoute(route);
  }

  /// Current OS permission, without prompting.
  Future<AuthorizationStatus> status() async {
    if (!supported) return AuthorizationStatus.denied;
    await _init();
    return (await FirebaseMessaging.instance.getNotificationSettings()).authorizationStatus;
  }

  static bool get canOpenSettings => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  Future<void> openSettings() => const MethodChannel('plaza/update').invokeMethod('alertSettings');

  /// True once on each phone, if it has never been asked.
  Future<bool> shouldOffer() async {
    try {
      if (await status() != AuthorizationStatus.notDetermined) return false;
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('alerts_offered') ?? false) return false;
      await prefs.setBool('alerts_offered', true);
      return true;
    } catch (_) {
      return false; // no Google services on this phone
    }
  }

  /// Prompts if needed, then registers the token. Returns true if enabled.
  Future<bool> enable() async {
    if (!supported) return false;
    try {
      await _init();
      final s = await FirebaseMessaging.instance.requestPermission(alert: true, badge: true, sound: true);
      if (s.authorizationStatus != AuthorizationStatus.authorized && s.authorizationStatus != AuthorizationStatus.provisional) return false;
      if (kIsWeb && Env.fcmVapidKey.isEmpty) {
        debugPrint('PushService: FCM_VAPID_KEY not set; web push disabled');
        return false;
      }
      // ignore: deprecated_member_use
      final t = await FirebaseMessaging.instance.getToken(vapidKey: kIsWeb ? Env.fcmVapidKey : null);
      if (t != null) await _save(t);
      return t != null;
    } catch (e) {
      debugPrint('PushService.enable failed: $e');
      return false;
    }
  }

  /// Registers silently if permission was already granted (call on sign-in).
  Future<void> syncIfGranted() async {
    try {
      final s = await status();
      if (s == AuthorizationStatus.authorized || s == AuthorizationStatus.provisional) await enable();
    } catch (_) {} // no Google services on this phone
  }

  Future<void> _save(String token) async {
    _token = token;
    if (_db.auth.currentUser == null) return;
    final platform = kIsWeb ? 'web' : defaultTargetPlatform.name;
    await _db.rpc('register_push_token', params: {'p_token': token, 'p_platform': platform});
  }

  /// Call before sign-out so this device stops getting the old user's pushes.
  Future<void> unregister() async {
    final t = _token;
    if (t == null) return;
    try {
      await _db.from('push_tokens').delete().eq('token', t);
    } catch (_) {}
  }

  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
  }
}

final pushServiceProvider = Provider<PushService>((ref) {
  final s = PushService(ref.watch(supabaseProvider), (route) => ref.read(routerProvider).push(route));
  ref.onDispose(s.dispose);
  return s;
});

/// OS permission state, for the settings switch and the inbox banner.
final pushStatusProvider = FutureProvider<AuthorizationStatus>((ref) => ref.watch(pushServiceProvider).status());
