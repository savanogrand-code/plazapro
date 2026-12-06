import 'package:flutter/material.dart';

/// Plaza Design System — Color Tokens
/// Light + Dark palettes for the Plaza student housing & marketplace app.
class AppColors {
  AppColors._();

  // ─── Light Theme ───────────────────────────────────────────────────
  static const Color lightBg = Color(0xFFFCFBF8);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightPrimary = Color(0xFF1C1917);
  static const Color lightAccent = Color(0xFFB86B00);
  static const Color lightTextPrimary = Color(0xFF1C1917);
  static const Color lightTextSecondary = Color(0xFF57534E);
  static const Color lightBorder = Color(0xFFEAE4DA);

  // ─── Light Theme Extended (refresh tokens) ─────────────────────────
  static const Color lightAccentSoft = Color(0xFFF8E8C8);
  static const Color lightAccentFaint = Color(0xFFFFFBF3);
  static const Color lightSurfaceAlt = Color(0xFFF7F3EC);
  static const Color lightShadow = Color(0x0F1C1917);

  // ─── Dark Theme ────────────────────────────────────────────────────
  static const Color darkBg = Color(0xFF0C0B0A);
  static const Color darkSurface = Color(0xFF161513);
  static const Color darkPrimary = Color(0xFFF5F5F4);
  static const Color darkAccent = Color(0xFFD4A574);
  static const Color darkTextPrimary = Color(0xFFF5F5F4);
  static const Color darkTextSecondary = Color(0xFFA8A29E);
  static const Color darkBorder = Color(0xFF292524);

  // ─── Dark Theme Extended (refresh tokens) ──────────────────────────
  static const Color darkAccentSoft = Color(0xFF2A2318);
  static const Color darkAccentFaint = Color(0xFF1C1813);
  static const Color darkSurfaceAlt = Color(0xFF1E1C19);
  static const Color darkShadow = Color(0x66000000);

  // ─── Semantic Colors ───────────────────────────────────────────────
  static const Color success = Color(0xFF16A34A);
  static const Color error = Color(0xFFDC2626);
  static const Color warning = Color(0xFFF59E0B);
  static const Color info = Color(0xFF2563EB);

  // ─── Brand Colors (external platforms) ─────────────────────────────
  static const Color whatsapp = Color(0xFF25D366);
  static const Color telegram = Color(0xFF0088CC);
}
