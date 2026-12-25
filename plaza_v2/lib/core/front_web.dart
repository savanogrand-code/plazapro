import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart';

@JS('plazaAsk')
external String? _asked;

/// Hears what was tapped on the page web/index.html shows, now or later.
void Function() onAsk(void Function(String what) heard) {
  void look() {
    final what = _asked;
    _asked = null;
    if (what != null) heard(what);
  }

  final listener = ((Event _) => look()).toJS;
  window.addEventListener('plaza-ask', listener);
  Timer.run(look);
  return () => window.removeEventListener('plaza-ask', listener);
}
