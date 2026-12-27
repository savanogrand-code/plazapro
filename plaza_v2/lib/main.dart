import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/campus.dart';
import 'core/config/env.dart';
import 'core/providers.dart';
import 'core/router/router.dart';
import 'core/seen.dart';
import 'core/theme/theme.dart';
import 'core/services/fault_reporter.dart';
import 'core/services/net_web.dart' if (dart.library.io) 'core/services/net_io.dart';
import 'core/services/push_service.dart';
import 'features/update/update_gate.dart';
import 'core/motion/motion.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false; // they ship in google_fonts/
  LicenseRegistry.addLicense(() async* {
    for (final f in ['DMSans', 'InstrumentSerif']) {
      yield LicenseEntryWithLineBreaks([f], await rootBundle.loadString('google_fonts/OFL-$f.txt'));
    }
  });
  usePathUrlStrategy(); // real paths, so shared and older links open the right page
  // Show opened listings and chats in the address bar, so refresh and copy-link work.
  GoRouter.optionURLReflectsImperativeAPIs = true;
  if (Env.isConfigured) {
    await [
      Supabase.initialize(url: Env.supabaseUrl, publishableKey: Env.supabaseAnonKey, httpClient: openConnections()),
      restoreReturn(),
      restoreCampus(),
      openSeen(),
    ].wait;
    FaultReporter.install();
    if (Supabase.instance.client.auth.currentUser == null) forgetMine();
    if (kIsWeb) Entrances.openSoon();
    runApp(const ProviderScope(retry: tryAgain, child: PlazaApp()));
  } else {
    runApp(const _MissingConfig());
  }
}

/// Three more tries within about three seconds, then the page says what's wrong. Riverpod's own way keeps people looking
/// at a spinner for more than half a minute. When the server says no, asking again doesn't help.
Duration? tryAgain(int count, Object error) =>
    count >= 3 || error is PostgrestException || error is AuthException || error is Error ? null : Duration(milliseconds: 400 << count);

class PlazaApp extends ConsumerWidget {
  const PlazaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Register this device for push whenever someone signs in (only if they
    // already granted permission; the prompt itself is opt-in from the UI).
    if (PushService.supported) {
      ref.listen(currentUserIdProvider, (prev, next) {
        if (next != null && next != prev) ref.read(pushServiceProvider).syncIfGranted();
      });
    }
    ref.listen(currentUserIdProvider, (before, now) {
      if (before != null && now != before) forgetMine();
    });
    ref.listen(myProfileProvider, (_, me) => ref.read(campusProvider.notifier).followProfile(me.value?.campusId));
    FaultReporter.screen = () => ref.read(routerProvider).routerDelegate.currentConfiguration.uri.path;
    final mode = switch (ref.watch(themeModeProvider)) {
      ThemeModeSetting.light => ThemeMode.light,
      ThemeModeSetting.dark => ThemeMode.dark,
      ThemeModeSetting.system => ThemeMode.system,
    };
    return MaterialApp.router(
      title: 'Plaza',
      debugShowCheckedModeBanner: false,
      theme: PlazaTheme.light(),
      darkTheme: PlazaTheme.dark(),
      themeMode: mode,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => UpdateGate(child: child!),
    );
  }
}

class _MissingConfig extends StatelessWidget {
  const _MissingConfig();
  @override
  Widget build(BuildContext context) => MaterialApp(
        theme: PlazaTheme.light(),
        home: const Scaffold(
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text('SUPABASE_ANON_KEY is missing.\nRun with --dart-define-from-file=../.env', textAlign: TextAlign.center),
            ),
          ),
        ),
      );
}
