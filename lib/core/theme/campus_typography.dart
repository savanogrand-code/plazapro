import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Campus UI — Typography Scale
/// Display headings: Instrument Serif / DM Serif Display (editorial, bold)
/// Interface text: DM Sans (clean, modern, highly legible)
abstract class CampusTextStyles {
  CampusTextStyles._();

  // ── Display — Serif Editorial Headings ────────────────────────────────────

  /// 48sp · Serif · Bold — Hero headlines (Welcome, splash)
  static TextStyle displayXL({Color? color}) => GoogleFonts.instrumentSerif(
        fontSize: 48,
        fontWeight: FontWeight.w700,
        height: 1.1,
        letterSpacing: -1.5,
        color: color,
      );

  /// 38sp · Serif · Bold — Screen-level hero headings
  static TextStyle displayLG({Color? color}) => GoogleFonts.instrumentSerif(
        fontSize: 38,
        fontWeight: FontWeight.w700,
        height: 1.15,
        letterSpacing: -1.0,
        color: color,
      );

  /// 28sp · Serif · SemiBold — Section feature headings
  static TextStyle displayMD({Color? color}) => GoogleFonts.dmSerifDisplay(
        fontSize: 28,
        fontWeight: FontWeight.w400,
        height: 1.2,
        letterSpacing: -0.5,
        color: color,
      );

  // ── Headings — Sans-Serif Interface ───────────────────────────────────────

  /// 24sp · Sans · Bold — Screen titles in app bar / page headers
  static TextStyle headingXL({Color? color}) => GoogleFonts.dmSans(
        fontSize: 24,
        fontWeight: FontWeight.w800,
        height: 1.2,
        letterSpacing: -0.5,
        color: color,
      );

  /// 20sp · Sans · Bold — Card / sheet headings
  static TextStyle headingLG({Color? color}) => GoogleFonts.dmSans(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 1.25,
        letterSpacing: -0.3,
        color: color,
      );

  /// 17sp · Sans · SemiBold — List item titles, sub-headings
  static TextStyle headingMD({Color? color}) => GoogleFonts.dmSans(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        height: 1.3,
        letterSpacing: -0.2,
        color: color,
      );

  /// 15sp · Sans · SemiBold — Small headings, section labels
  static TextStyle headingSM({Color? color}) => GoogleFonts.dmSans(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: color,
      );

  // ── Section Header ─────────────────────────────────────────────────────────

  /// 19sp · Serif — Feed section headers (e.g. "Featured Hostels")
  static TextStyle sectionTitle({Color? color}) => GoogleFonts.instrumentSerif(
        fontSize: 19,
        fontWeight: FontWeight.w700,
        height: 1.2,
        letterSpacing: -0.2,
        color: color,
      );

  // ── Body ───────────────────────────────────────────────────────────────────

  /// 16sp · Sans · Regular — Primary body copy
  static TextStyle bodyLG({Color? color}) => GoogleFonts.dmSans(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 1.6,
        color: color,
      );

  /// 14sp · Sans · Regular — Secondary body, descriptions
  static TextStyle bodyMD({Color? color}) => GoogleFonts.dmSans(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.55,
        color: color,
      );

  /// 12sp · Sans · Regular — Captions, helper text
  static TextStyle bodySM({Color? color}) => GoogleFonts.dmSans(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.5,
        color: color,
      );

  /// Alias for captions / helper text
  static TextStyle caption({Color? color}) => bodySM(color: color);

  // ── Labels & Buttons ───────────────────────────────────────────────────────

  /// 16sp · Sans · SemiBold — Primary button text
  static TextStyle buttonLG({Color? color}) => GoogleFonts.dmSans(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.0,
        letterSpacing: 0.1,
        color: color,
      );

  /// 14sp · Sans · SemiBold — Secondary button / tab text
  static TextStyle buttonMD({Color? color}) => GoogleFonts.dmSans(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.0,
        letterSpacing: 0.1,
        color: color,
      );

  /// 13sp · Sans · Medium — Tag, chip, pill labels
  static TextStyle labelLG({Color? color}) => GoogleFonts.dmSans(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        height: 1.0,
        color: color,
      );

  /// 11sp · Sans · SemiBold — Badge labels, micro chips
  static TextStyle labelMD({Color? color}) => GoogleFonts.dmSans(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        height: 1.0,
        letterSpacing: 0.3,
        color: color,
      );

  /// 10sp · Sans · Bold — Tiny badges, overline labels
  static TextStyle labelSM({Color? color}) => GoogleFonts.dmSans(
        fontSize: 10,
        fontWeight: FontWeight.w700,
        height: 1.0,
        letterSpacing: 0.8,
        color: color,
      );

  // ── Price ──────────────────────────────────────────────────────────────────

  /// 22sp · Sans · ExtraBold · Amber — Listing card price
  static TextStyle price({Color? color}) => GoogleFonts.dmSans(
        fontSize: 22,
        fontWeight: FontWeight.w800,
        height: 1.0,
        letterSpacing: -0.3,
        color: color,
      );

  /// 30sp · Sans · ExtraBold · Amber — Detail page hero price
  static TextStyle priceXL({Color? color}) => GoogleFonts.dmSans(
        fontSize: 30,
        fontWeight: FontWeight.w800,
        height: 1.0,
        letterSpacing: -0.5,
        color: color,
      );

  // ── Metadata ───────────────────────────────────────────────────────────────

  /// Timestamp, location, meta info — 12sp regular
  static TextStyle meta({Color? color}) => GoogleFonts.dmSans(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: color,
      );
}
