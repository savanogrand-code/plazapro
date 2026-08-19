import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Plaza Design System — Typography Tokens
/// DM Sans for UI text, Instrument Serif for display headings.
class AppTypography {
  AppTypography._();

  // ─── DM Sans (UI text) ────────────────────────────────────────────
  static TextStyle get bodySmall => GoogleFonts.dmSans(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );

  static TextStyle get bodyMedium => GoogleFonts.dmSans(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );

  static TextStyle get bodyLarge => GoogleFonts.dmSans(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );

  static TextStyle get labelSmall => GoogleFonts.dmSans(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.5,
  );

  static TextStyle get labelMedium => GoogleFonts.dmSans(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.4,
  );

  static TextStyle get labelLarge => GoogleFonts.dmSans(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.1,
  );

  static TextStyle get titleSmall =>
      GoogleFonts.dmSans(fontSize: 14, fontWeight: FontWeight.w600);

  static TextStyle get titleMedium =>
      GoogleFonts.dmSans(fontSize: 16, fontWeight: FontWeight.w600);

  static TextStyle get titleLarge =>
      GoogleFonts.dmSans(fontSize: 22, fontWeight: FontWeight.w600);

  // ─── Instrument Serif (Display headings) ──────────────────────────
  static TextStyle get displaySmall =>
      GoogleFonts.instrumentSerif(fontSize: 28, fontWeight: FontWeight.w400);

  static TextStyle get displayMedium =>
      GoogleFonts.instrumentSerif(fontSize: 36, fontWeight: FontWeight.w400);

  static TextStyle get displayLarge =>
      GoogleFonts.instrumentSerif(fontSize: 45, fontWeight: FontWeight.w400);

  static TextStyle get headlineSmall =>
      GoogleFonts.instrumentSerif(fontSize: 24, fontWeight: FontWeight.w400);

  static TextStyle get headlineMedium =>
      GoogleFonts.instrumentSerif(fontSize: 28, fontWeight: FontWeight.w400);

  static TextStyle get headlineLarge =>
      GoogleFonts.instrumentSerif(fontSize: 32, fontWeight: FontWeight.w400);
}
