import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:google_fonts/google_fonts.dart';

import 'app.dart';
import 'core/constants/app_constants.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();

  // ── Image cache tuning ───────────────────────────────────────────────────
  // Tuned for ultra-lightweight performance & zero-jank scrolling on budget
  // Android devices (2GB–4GB RAM). Prevents LMK (Low Memory Killer) crashes.
  PaintingBinding.instance.imageCache.maximumSizeBytes = 35 * 1024 * 1024; // 35 MB
  PaintingBinding.instance.imageCache.maximumSize = 60;                     // 60 images

  // Configure GoogleFonts to allow runtime fetching of fonts (DM Sans, Instrument Serif)
  GoogleFonts.config.allowRuntimeFetching = true;

  // Global Error Boundary & Crash Telemetry
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    debugPrint('Plaza Global FlutterError: ${details.exceptionAsString()}');
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    debugPrint('Plaza Global Unhandled Async Error: $error\n$stack');
    return true;
  };

  // Lock to portrait orientation (mobile only — web doesn't support this)
  if (!kIsWeb) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  // Initialize Supabase
  await Supabase.initialize(
    url: AppConstants.supabaseUrl,
    publishableKey: AppConstants.supabaseAnonKey,
  );

  runApp(const ProviderScope(child: PlazaApp()));
}
