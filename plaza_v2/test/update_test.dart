import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plaza/core/theme/theme.dart';
import 'package:plaza/features/update/update.dart';
import 'package:plaza/features/update/update_gate.dart';

final json = {
  'package': 'shop.plazapro.plaza', 'version': '2.0.1', 'build': 21, 'notes': ['Faster chats'], //
  'files': {
    'arm64-v8a': {'name': 'plaza-2.0.1.apk', 'size': 38000000, 'sha256': 'a' * 64},
    'armeabi-v7a': {'name': 'plaza-2.0.1-32bit.apk', 'size': 35000000, 'sha256': 'b' * 64},
  },
};
AppUpdate? ask(Object? j, {String package = 'shop.plazapro.plaza', int code = 2020, List<String> abis = const ['arm64-v8a', 'armeabi-v7a']}) => updateFor(j, package: package, code: code, abis: abis);

class Fake extends Updater {
  AppUpdate? next;
  int checks = 0, downloads = 0;
  bool downloadFails = false;
  final installed = <String>[];
  Completer<void>? hold;
  @override
  Future<AppUpdate?> check() async => (checks++, next).$2;
  @override
  Future<String> download(AppUpdate u, void Function(double) progress) async {
    downloads++;
    if (downloadFails) throw Exception();
    progress(.42);
    await hold?.future;
    return 'x.apk';
  }

  @override
  Future<void> install(String path) async => installed.add(path);
}

void main() {
  test('only an older app of the same kind is told to update', () {
    expect(ask(json)!.file, 'plaza-2.0.1.apk');
    expect(ask(json, code: 1020, abis: ['armeabi-v7a'])!.file, 'plaza-2.0.1-32bit.apk');
    expect(ask(json, code: 2021), null);
    expect(ask(json, code: 2022), null);
    expect(ask(json, package: 'shop.plazapro.plaza.test'), null);
    expect(ask(json, abis: ['x86_64']), null);
  });
  test('a broken or odd version file never locks anyone out', () {
    for (final bad in [null, 'x', [], {}, {...json, 'build': '21'}, {...json, 'files': {}}]) {
      expect(ask(bad), null, reason: '$bad');
    }
    for (final f in [{'name': '../../evil/x.apk'}, {'name': 'https://evil.example/x.apk'}, {'sha256': ''}, {'size': 0}]) {
      expect(ask({...json, 'files': {'arm64-v8a': {...(json['files'] as Map)['arm64-v8a'] as Map, ...f}}}), null, reason: '$f');
    }
    expect(ask(json)!.url.host, 'api.plazapro.shop');
  });

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    PlazaTheme.light();
    await GoogleFonts.pendingFonts();
  });
  Future<void> open(WidgetTester t, Fake f, {DateTime Function() now = DateTime.now, Size size = const Size(320, 640), double text = 1}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [updaterProvider.overrideWithValue(f)],
      child: MaterialApp(
        theme: PlazaTheme.light(),
        builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(text)), child: UpdateGate(now: now, child: child!)),
        home: const Scaffold(body: Text('The app')),
      ),
    ));
    await t.pump();
    await t.pump();
  }

  testWidgets('an old app is covered, downloads, and opens the installer', (t) async {
    final f = Fake()..next = ask(json)..hold = Completer();
    await open(t, f, text: 2);
    expect(find.text('Update Plaza'), findsOneWidget);
    expect(find.text('The app').hitTestable(), findsNothing);
    await t.ensureVisible(find.text('Update now (38 MB)'));
    await t.tap(find.text('Update now (38 MB)'));
    await t.pump();
    expect(find.textContaining('42%'), findsOneWidget);
    f.hold!.complete();
    await t.pumpAndSettle();
    expect(f.installed, ['x.apk']);
    expect(find.text('Install'), findsOneWidget); // they said no to Android: ask again, never let them past
    expect(t.takeException(), null);
  });

  testWidgets('a failed download can be tried again', (t) async {
    final f = Fake()..next = ask(json)..downloadFails = true;
    await open(t, f);
    await t.tap(find.text('Update now (38 MB)'));
    await t.pumpAndSettle();
    expect(find.textContaining("didn't finish"), findsOneWidget);
    expect(find.text('Download in the browser'), findsOneWidget);
    f.downloadFails = false;
    await t.tap(find.text('Update now (38 MB)'));
    await t.pumpAndSettle();
    expect(f.installed, ['x.apk']);
  });

  testWidgets('no update: the app is untouched, and a quick trip to pay is not interrupted', (t) async {
    var clock = DateTime(2027);
    final f = Fake();
    await open(t, f, now: () => clock);
    expect(find.text('The app').hitTestable(), findsOneWidget);
    f.next = ask(json);
    Future<void> away(Duration d) async {
      for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        t.binding.handleAppLifecycleStateChanged(s);
      }
      clock = clock.add(d);
      for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        t.binding.handleAppLifecycleStateChanged(s);
      }
      await t.pumpAndSettle();
    }

    await away(const Duration(minutes: 5));
    expect(find.text('Update Plaza'), findsNothing);
    await away(const Duration(hours: 1));
    expect(find.text('Update Plaza'), findsOneWidget);
  });
}
