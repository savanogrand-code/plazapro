/// Campus UI — Spacing & Radius Token System
abstract class CampusSpacing {
  CampusSpacing._();

  static const double xs   =  4.0;
  static const double sm   =  8.0;
  static const double md   = 12.0;
  static const double lg   = 16.0;
  static const double xl   = 20.0;
  static const double xxl  = 24.0;
  static const double xxxl = 32.0;
  static const double huge = 48.0;
  static const double massive = 64.0;

  /// Standard horizontal page padding
  static const double pagePadding = 20.0;

  /// Vertical gap between feed sections
  static const double sectionGap = 28.0;

  /// Vertical gap between cards in a list
  static const double cardGap = 12.0;
}

/// Campus UI — Border Radius Tokens
abstract class CampusRadius {
  CampusRadius._();

  static const double xs   =  6.0;
  static const double sm   =  8.0;
  static const double md   = 12.0;
  static const double lg   = 16.0;
  static const double xl   = 20.0;
  static const double xxl  = 28.0;

  /// Pill shape — for chips, tags, badges, FAB
  static const double full = 999.0;
}
