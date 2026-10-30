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
  // Default Flutter limits (1,000 images / 100 MB) are too small for a feed
  // app with many listing photos. Increase so images don't disappear after
  // scrolling through the Discover / Housing / Marketplace pages.
  PaintingBinding.instance.imageCache.maximumSize = 300;             // 300 images
  PaintingBinding.instance.imageCache.maximumSizeBytes = 300 << 20;  // 300 MB

  // Configure GoogleFonts to allow runtime fetching of fonts (DM Sans, Instrument Serif)
  GoogleFonts.config.allowRuntimeFetching = true;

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
