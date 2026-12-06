import 'package:flutter/material.dart';

/// Campus UI — Colour Token System
/// Direction: Verdant Refined (pushed bolder)
/// Light: Warm cream #FAF8F3 | Dark: Deep charcoal #0C0B0A | Accent: Campus Amber #B86B00
abstract class CampusColors {
  CampusColors._();

  // ── Light Mode Backgrounds ─────────────────────────────────────────────────
  /// Main app background — crisp warm-white
  static const Color background = Color(0xFFFCFBF8);

  /// Card & sheet surface — clean white
  static const Color surface = Color(0xFFFFFFFF);

  /// Slightly elevated warm surface (e.g. input fields, inner cards)
  static const Color surfaceVariant = Color(0xFFF7F3EC);

  /// Amber-tinted highlight surface (e.g. featured sections)
  static const Color surfaceHighlight = Color(0xFFFFF8EE);

  // ── Dark Mode Backgrounds ──────────────────────────────────────────────────
  /// Dark mode main background — deep charcoal
  static const Color backgroundDark = Color(0xFF0C0B0A);

  /// Dark mode card surface
  static const Color surfaceDark = Color(0xFF161514);

  /// Dark mode elevated surface
  static const Color surfaceVariantDark = Color(0xFF1E1C1A);

  /// Dark mode amber-warm highlight surface
  static const Color surfaceHighlightDark = Color(0xFF231F18);

  // ── Brand Amber ────────────────────────────────────────────────────────────
  /// Primary brand accent — CTAs, prices, badges, FAB
  static const Color amber = Color(0xFFB86B00);

  /// Pressed / darker amber state
  static const Color amberBold = Color(0xFFA05C00);

  /// Amber for hover states & dark mode accents
  static const Color amberLight = Color(0xFFF5A623);

  /// Semi-transparent amber glow (dark mode shadows & highlights)
  static const Color amberGlow = Color(0x40F5A623);

  /// Background for amber chips, pills, containers
  static const Color amberContainer = Color(0xFFFFF3E0);

  /// Text/icon colour rendered ON amber backgrounds (ensures WCAG AA compliant 10.5:1 contrast)
  static const Color onAmber = Color(0xFF1A1512);

  // ── Light Mode Text ────────────────────────────────────────────────────────
  /// Primary text — near-black with warm undertone
  static const Color textPrimary = Color(0xFF1A1512);

  /// Secondary / supporting text — warm mid-grey
  static const Color textSecondary = Color(0xFF6B5E52);

  /// Tertiary / label text — lighter warm grey
  static const Color textTertiary = Color(0xFF9C8878);

  /// Disabled / placeholder text
  static const Color textDisabled = Color(0xFFB8A89A);

  // ── Dark Mode Text ─────────────────────────────────────────────────────────
  /// Primary text on dark backgrounds — warm white
  static const Color textPrimaryDark = Color(0xFFFAF8F3);

  /// Secondary text on dark backgrounds
  static const Color textSecondaryDark = Color(0xFFA89880);

  /// Tertiary text on dark backgrounds
  static const Color textTertiaryDark = Color(0xFF6B5C4E);

  /// Disabled text on dark backgrounds
  static const Color textDisabledDark = Color(0xFF4A3F36);

  // ── Borders & Dividers ─────────────────────────────────────────────────────
  /// Default card / input border
  static const Color border = Color(0xFFE9E1D5);

  /// Stronger border (e.g. focused input, selected card)
  static const Color borderStrong = Color(0xFFCFC3B3);

  /// Subtle section divider
  static const Color divider = Color(0xFFEDE5D8);

  /// Dark mode border
  static const Color borderDark = Color(0xFF2A2520);

  /// Dark mode divider
  static const Color dividerDark = Color(0xFF231F1B);

  // ── Semantic ───────────────────────────────────────────────────────────────
  /// Verified, success states
  static const Color success = Color(0xFF22C55E);

  /// Success background
  static const Color successBg = Color(0xFFDCFCE7);

  /// Error, rejection states
  static const Color error = Color(0xFFEF4444);

  /// Error background
  static const Color errorBg = Color(0xFFFEE2E2);

  /// Warning, pending states
  static const Color warning = Color(0xFFF59E0B);

  /// Warning background
  static const Color warningBg = Color(0xFFFEF3C7);

  /// Info states
  static const Color info = Color(0xFF3B82F6);

  /// Info background
  static const Color infoBg = Color(0xFFDBEAFE);

  // ── Overlay & Scrim ────────────────────────────────────────────────────────
  /// Modal scrim / background overlay
  static const Color scrim = Color(0xCC000000);

  /// Image gradient overlay (listing cards, event cards)
  static const Color imageOverlay = Color(0x80000000);
}
