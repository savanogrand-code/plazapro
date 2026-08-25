import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Plaza Design System — Typography Tokens
/// DM Sans for UI text, Instrument Serif for display headings.
class AppTypography {
  AppTypography._();

  // ─── DM Sans (UI text) ────────────────────────────────────────────
  static final TextStyle bodySmall = GoogleFonts.dmSans(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );

  static final TextStyle bodyMedium = GoogleFonts.dmSans(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );

  static final TextStyle bodyLarge = GoogleFonts.dmSans(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );

  static final TextStyle labelSmall = GoogleFonts.dmSans(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.5,
  );

  static final TextStyle labelMedium = GoogleFonts.dmSans(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.4,
  );

  static final TextStyle labelLarge = GoogleFonts.dmSans(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.1,
  );

  static final TextStyle titleSmall =
      GoogleFonts.dmSans(fontSize: 14, fontWeight: FontWeight.w600);

  static final TextStyle titleMedium =
      GoogleFonts.dmSans(fontSize: 16, fontWeight: FontWeight.w600);

  static final TextStyle titleLarge =
      GoogleFonts.dmSans(fontSize: 22, fontWeight: FontWeight.w600);

  // ─── Instrument Serif (Display headings) ──────────────────────────
  static final TextStyle displaySmall =
      GoogleFonts.instrumentSerif(fontSize: 28, fontWeight: FontWeight.w400);

  static final TextStyle displayMedium =
      GoogleFonts.instrumentSerif(fontSize: 36, fontWeight: FontWeight.w400);

  static final TextStyle displayLarge =
      GoogleFonts.instrumentSerif(fontSize: 45, fontWeight: FontWeight.w400);

  static final TextStyle headlineSmall =
      GoogleFonts.instrumentSerif(fontSize: 24, fontWeight: FontWeight.w400);

  static final TextStyle headlineMedium =
      GoogleFonts.instrumentSerif(fontSize: 28, fontWeight: FontWeight.w400);

  static final TextStyle headlineLarge =
      GoogleFonts.instrumentSerif(fontSize: 32, fontWeight: FontWeight.w400);
}
