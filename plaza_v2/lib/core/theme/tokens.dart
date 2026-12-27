import 'package:material_ui/material_ui.dart';

/// Verdant 2.0 — design tokens.
/// Every text/background pair here meets WCAG AA (4.5:1) for body text.
class PColors {
  PColors._();
  // Brand
  static const amber = Color(0xFFB86B00); // primary fills, icons
  static const amberInk = Color(0xFF8A5000); // amber text on cream (5.9:1)
  static const amberSoft = Color(0xFFF5E8D3); // tinted chips / badges
  static const amberDark = Color(0xFFE5A03A); // primary on dark surfaces
  static const gold = Color(0xFFB69265); // logo mark

  // Light
  static const cream = Color(0xFFFAF8F3);
  static const paper = Color(0xFFFFFFFF);
  static const sand = Color(0xFFF2EDE4); // sunken / input fill
  static const line = Color(0xFFE9E1D5);
  static const ink = Color(0xFF1C1917);
  static const inkMuted = Color(0xFF5F574E); // 6.6:1 on cream

  // Dark
  static const night = Color(0xFF0C0B0A);
  static const nightSurface = Color(0xFF161514);
  static const nightRaised = Color(0xFF201E1C);
  static const nightLine = Color(0xFF2E2B27);
  static const bone = Color(0xFFF3EEE6);
  static const boneMuted = Color(0xFFA89F93);

  // Semantic
  static const verified = Color(0xFF2F7D4F);
  static const verifiedSoft = Color(0xFFE3F1E8);
  static const danger = Color(0xFFB3261E);
  static const info = Color(0xFF2B5F8A);
}

class PSpace {
  PSpace._();
  static const xs = 4.0, sm = 8.0, md = 12.0, lg = 16.0, xl = 24.0, xxl = 32.0, xxxl = 48.0;
  static const page = EdgeInsets.symmetric(horizontal: 16);
}

class PRadius {
  PRadius._();
  static const sm = 6.0, md = 10.0, lg = 12.0, xl = 16.0, pill = 999.0;
  static BorderRadius all(double r) => BorderRadius.circular(r);
}

class PMotion {
  PMotion._();
  // The small stuff. How things enter, spring and fly is in core/motion.
  static const fast = Duration(milliseconds: 120);
  static const base = Duration(milliseconds: 160);
  static const curve = Curves.easeOut;
}
