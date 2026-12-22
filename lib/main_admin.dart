import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_fonts/google_fonts.dart';

import 'admin_app.dart';
import 'core/constants/app_constants.dart';
import 'features/admin/providers/admin_campus_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();

  // ── Image cache tuning ───────────────────────────────────────────────────
  // Tuned for responsive browser tabs & low memory usage
  PaintingBinding.instance.imageCache.maximumSize = 80;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 50 * 1024 * 1024; // 50 MB

  // Configure GoogleFonts to allow runtime fetching
  GoogleFonts.config.allowRuntimeFetching = true;

  // Global Error Boundary & Crash Telemetry
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    debugPrint('Plaza Admin FlutterError: ${details.exceptionAsString()}');
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    debugPrint('Plaza Admin Unhandled Async Error: $error\n$stack');
    return true;
  };

  // Initialize Supabase
  await Supabase.initialize(
    url: AppConstants.supabaseUrl,
    publishableKey: AppConstants.supabaseAnonKey,
  );

  await restoreAdminCampus();

  runApp(const ProviderScope(child: PlazaAdminApp()));
}
