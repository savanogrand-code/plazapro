import 'package:flutter/material.dart';
import 'campus_colors.dart';

/// Campus UI — Shadow / Elevation Tokens
abstract class CampusShadows {
  CampusShadows._();

  /// No elevation
  static const List<BoxShadow> none = [];

  /// Subtle card lift — for listing cards, surface cards
  static const List<BoxShadow> cardLight = [
    BoxShadow(
      color: Color(0x0D1A1512),
      blurRadius: 8,
      offset: Offset(0, 2),
    ),
    BoxShadow(
      color: Color(0x0A1A1512),
      blurRadius: 24,
      offset: Offset(0, 8),
    ),
  ];

  /// Stronger card shadow — for featured / elevated cards
  static const List<BoxShadow> card = [
    BoxShadow(
      color: Color(0x141A1512),
      blurRadius: 16,
      offset: Offset(0, 4),
    ),
    BoxShadow(
      color: Color(0x0A1A1512),
      blurRadius: 40,
      offset: Offset(0, 12),
    ),
  ];

  /// Bottom sheet shadow
  static const List<BoxShadow> sheet = [
    BoxShadow(
      color: Color(0x401A1512),
      blurRadius: 48,
      offset: Offset(0, -8),
    ),
  ];

  /// Amber primary button glow
  static const List<BoxShadow> amberButton = [
    BoxShadow(
      color: Color(0x50B86B00),
      blurRadius: 16,
      offset: Offset(0, 6),
    ),
  ];

  /// Bottom nav bar shadow
  static const List<BoxShadow> bottomNav = [
    BoxShadow(
      color: Color(0x181A1512),
      blurRadius: 20,
      offset: Offset(0, -4),
    ),
  ];

  /// Dark mode card shadow (warm-tinted)
  static const List<BoxShadow> cardDark = [
    BoxShadow(
      color: Color(0x40000000),
      blurRadius: 20,
      offset: Offset(0, 6),
    ),
  ];

  /// Amber glow for dark mode FAB / highlighted elements
  static List<BoxShadow> amberGlow = [
    BoxShadow(
      color: CampusColors.amberGlow,
      blurRadius: 24,
      spreadRadius: 2,
      offset: const Offset(0, 4),
    ),
  ];
}
