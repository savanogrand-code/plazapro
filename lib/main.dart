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
  // Reduced from 300 MB / 300 images to 100 MB / 150 images (FIX F21) to
  // prevent excessive memory pressure on mid-range Android devices while still
  // keeping enough room for a typical feed-browsing session.
  PaintingBinding.instance.imageCache.maximumSizeBytes = 100 * 1024 * 1024; // 100 MB
  PaintingBinding.instance.imageCache.maximumSize = 150;             // 150 images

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
