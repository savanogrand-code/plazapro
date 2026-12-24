import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'front_none.dart' if (dart.library.js_interop) 'front_web.dart' as page;

/// web/index.html shows the first page while Plaza downloads. When someone taps something there that only the app can do,
/// the app takes over and carries on with it: "message", "save:`<id>`", "category:books" …
class FrontAsk extends Notifier<String?> {
  Timer? _late;

  @override
  String? build() {
    final stop = page.onAsk((what) {
      _late?.cancel();
      _late = Timer(const Duration(seconds: 6), () => state = null); // nobody here can do it: don't surprise them later
      state = what;
    });
    ref.onDispose(() {
      stop();
      _late?.cancel();
    });
    return null;
  }

  bool take(String what) {
    if (state != what) return false;
    state = null;
    return true;
  }
}

final frontAskProvider = NotifierProvider<FrontAsk, String?>(FrontAsk.new);

/// Call in build: runs [run] once if [what] was tapped on the first page.
void onFrontAsk(BuildContext context, WidgetRef ref, String what, VoidCallback run) {
  if (!ref.watch(frontAskProvider.select((a) => a == what))) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    // Tabs that aren't open are built too
    if (context.mounted && TickerMode.valuesOf(context).enabled && ref.read(frontAskProvider.notifier).take(what)) run();
  });
}
