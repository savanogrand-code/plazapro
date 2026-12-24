import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'seen_web.dart' if (dart.library.io) 'seen_io.dart' as store;

/// Rows as the server sends them.
typedef Rows = List<Map<String, dynamic>>;

/// Starts asking now, to wait for later. Supabase sends a request again each time its own future is waited for;
/// this one is sent once.
Future<T> askNow<T>(Future<T> Function() ask) {
  Future<T> once() async => await ask();
  return once()..ignore();
}

/// What this device saw last time, so a page opens with it at once and catches up behind the scenes.
///
/// Names that start with "my." belong to whoever is signed in, and [forgetMine] wipes them.
/// Messages, phone numbers and ID papers never go in here.
Future<void> openSeen() => store.open();

Object? seen(String name) => _decode(store.read(name));

void keepSeen(String name, Object? json) => store.write(name, jsonEncode(json));

void forgetMine() => store.forget('my.');

Object? _decode(String? text) {
  if (text == null) return null;
  try {
    return jsonDecode(text);
  } catch (_) {
    return null; // not ours, or half written
  }
}

/// Reads remembered rows. Null when there are none, or when an older app wrote them another way.
List<T>? seenRows<T>(String? name, T Function(Map<String, dynamic>) read) {
  if (name == null) return null;
  try {
    return [for (final r in seen(name) as List) read(r as Map<String, dynamic>)];
  } catch (_) {
    return null;
  }
}

/// Asks the server again in a while, because this time it couldn't be reached.
void askAgainSoon(Ref ref) {
  if (!ref.mounted) return;
  final again = Timer(const Duration(seconds: 20), ref.invalidateSelf);
  ref.onDispose(again.cancel);
}

/// For small things most pages need: first what was seen last time, then what the server says now.
mixin SeenFirst<T> on AsyncNotifier<T> {
  /// Without a [name], nothing is remembered.
  @protected
  Future<T> seenFirst(String? name, Future<Object?> Function() ask, T Function(Object? json) read) async {
    final r = ref; // this run's own: it ends when someone signs out, and then nothing may be written
    final text = name == null ? null : store.read(name);
    T? before;
    if (text != null) {
      try {
        before = read(jsonDecode(text));
      } catch (_) {} // an older app wrote it another way
    }
    if (before != null && !r.isRefresh) state = AsyncData(before);
    try {
      final json = await ask();
      final now = jsonEncode(json);
      // The same object again, so nothing that depends on it loads twice
      if (before != null && now == text) return before;
      if (name != null && r.mounted) store.write(name, now);
      return read(json);
    } catch (_) {
      if (before == null) rethrow;
      askAgainSoon(r);
      return before; // no connection: better than nothing
    }
  }
}

typedef First<T> = Future<T> Function(String? name, Future<Object?> Function() ask, T Function(Object? json) read);

/// The same without a class of its own, for things nobody changes from inside the app.
class SeenNotifier<T> extends AsyncNotifier<T> with SeenFirst<T> {
  SeenNotifier(this._build);
  final FutureOr<T> Function(Ref ref, First<T> first) _build;

  @override
  FutureOr<T> build() => _build(ref, seenFirst);
}
