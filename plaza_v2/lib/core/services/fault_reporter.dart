import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show NetworkImageLoadException;
import 'package:supabase_flutter/supabase_flutter.dart';

/// Tells our own server when the app breaks, so we hear about it without anyone writing in.
/// Sends what broke, where, the app version and the kind of phone. Never who it was; the server also cuts out
/// emails, phone numbers and ids.
class FaultReporter {
  FaultReporter._();
  static final _sent = <String>{};
  static String? _version;

  /// The page someone is on. Set by the app once the router exists.
  static String Function()? screen;

  static void install() {
    if (kDebugMode) return;
    final before = FlutterError.onError;
    FlutterError.onError = (d) {
      before?.call(d);
      if (!d.silent) report(d.exception, d.stack);
    };
    PlatformDispatcher.instance.onError = (e, s) {
      report(e, s);
      return false; // still written to the phone's own log
    };
  }

  /// Being offline, or the server saying no, isn't the app breaking.
  @visibleForTesting
  static bool worthSending(Object e) {
    if (e is AuthException || e is PostgrestException || e is StorageException || e is TimeoutException || e is RealtimeSubscribeException) return false;
    if (e is NetworkImageLoadException) return false;
    if (e is MissingPluginException) return true;
    final t = '${e.runtimeType} $e';
    return !RegExp(r'SocketException|ClientException|HandshakeException|HttpException|WebSocket|Failed host lookup|Connection (closed|reset|refused)|Failed to fetch|XMLHttpRequest|HTTP request failed|RealtimeSubscribe').hasMatch(t);
  }

  static Future<void> report(Object e, StackTrace? s) async {
    try {
      if (!worthSending(e)) return;
      final stack = '${s ?? ''}'.split('\n').where((l) => l.trim().isNotEmpty).take(25).join('\n');
      // One report for each fault, and at most ten each time the app is open
      if (_sent.length >= 10 || !_sent.add('${e.runtimeType}${stack.split('\n').take(3).join()}')) return;
      await Supabase.instance.client.rpc('report_fault', params: {
        'p_app': _version ??= await _readVersion(),
        'p_platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
        'p_screen': screen?.call(),
        'p_error': '$e',
        'p_stack': stack,
      }).timeout(const Duration(seconds: 15));
    } catch (_) {} // reporting must never cause a problem of its own
  }

  static Future<String> _readVersion() async {
    if (kIsWeb) return 'web';
    final info = await const MethodChannel('plaza/update').invokeMapMethod<String, dynamic>('info');
    return '${info?['name'] ?? 'app'}+${info?['code'] ?? 0}';
  }
}
