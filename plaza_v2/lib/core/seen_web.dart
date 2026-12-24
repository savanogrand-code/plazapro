import 'package:web/web.dart';

/// web/index.html reads and writes the same names, so the page it shows while Plaza downloads
/// and the app that takes over agree.
const _start = 'plaza.';

/// Starts again after two weeks away, or when the copies take much of the room the browser gives a site: signing in
/// needs some of it too.
Future<void> open() async {
  try {
    final all = window.localStorage;
    var size = 0;
    for (var i = 0; i < all.length; i++) {
      final k = all.key(i)!;
      if (k.startsWith(_start)) size += all.getItem(k)!.length;
    }
    final now = DateTime.now().millisecondsSinceEpoch, last = int.tryParse(all.getItem('${_start}visit') ?? '') ?? 0;
    if (size > 1500000 || now - last > const Duration(days: 14).inMilliseconds) forget('');
    all.setItem('${_start}visit', '$now');
  } catch (_) {}
}

String? read(String name) {
  try {
    return window.localStorage.getItem('$_start$name');
  } catch (_) {
    return null; // some browsers block it
  }
}

void write(String name, String text) {
  try {
    window.localStorage.setItem('$_start$name', text);
  } catch (_) {
    forget(''); // full: start again
  }
}

void forget(String start) {
  try {
    final all = window.localStorage;
    for (var i = all.length - 1; i >= 0; i--) {
      final k = all.key(i);
      if (k != null && k.startsWith('$_start$start')) all.removeItem(k);
    }
  } catch (_) {}
}
