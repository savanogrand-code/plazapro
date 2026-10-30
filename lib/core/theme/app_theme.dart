import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'campus_colors.dart';
import 'campus_typography.dart';
import 'campus_spacing.dart';

/// Campus UI — App Theme
/// Verdant Refined: warm cream light mode + deep charcoal dark mode
/// Bold amber accent throughout.
abstract class AppTheme {
  AppTheme._();

  // ── Light Theme ───────────────────────────────────────────────────────────

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: CampusColors.background,
        colorScheme: const ColorScheme.light(
          primary: CampusColors.amber,
          onPrimary: CampusColors.onAmber,
          primaryContainer: CampusColors.amberContainer,
          onPrimaryContainer: CampusColors.amberBold,
          secondary: CampusColors.amber,
          onSecondary: CampusColors.onAmber,
          surface: CampusColors.surface,
          onSurface: CampusColors.textPrimary,
          surfaceContainerHighest: CampusColors.surfaceVariant,
          onSurfaceVariant: CampusColors.textSecondary,
          outline: CampusColors.border,
          outlineVariant: CampusColors.divider,
          error: CampusColors.error,
          onError: Colors.white,
          shadow: Color(0x141A1512),
        ),
        textTheme: _buildTextTheme(Brightness.light),
        appBarTheme: AppBarTheme(
          backgroundColor: CampusColors.background,
          foregroundColor: CampusColors.textPrimary,
          elevation: 0,
          scrolledUnderElevation: 1,
          shadowColor: CampusColors.border,
          surfaceTintColor: Colors.transparent,
          centerTitle: false,
          titleTextStyle: CampusTextStyles.headingXL(color: CampusColors.textPrimary),
          iconTheme: const IconThemeData(color: CampusColors.textPrimary, size: 24),
          systemOverlayStyle: SystemUiOverlayStyle.dark,
        ),
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: CampusColors.surface,
          selectedItemColor: CampusColors.amber,
          unselectedItemColor: CampusColors.textTertiary,
          elevation: 0,
          type: BottomNavigationBarType.fixed,
          showSelectedLabels: true,
          showUnselectedLabels: true,
          selectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          unselectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
        ),
        cardTheme: CardThemeData(
          color: CampusColors.surface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CampusRadius.lg),
            side: const BorderSide(color: CampusColors.border, width: 1),
          ),
          margin: EdgeInsets.zero,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: CampusColors.surfaceVariant,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(CampusRadius.md),
            borderSide: const BorderSide(color: CampusColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(CampusRadius.md),
            borderSide: const BorderSide(color: CampusColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(CampusRadius.md),
            borderSide: const BorderSide(color: CampusColors.amber, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(CampusRadius.md),
            borderSide: const BorderSide(color: CampusColors.error),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          hintStyle: CampusTextStyles.bodyMD(color: CampusColors.textDisabled),
          labelStyle: CampusTextStyles.bodyMD(color: CampusColors.textSecondary),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: CampusColors.amber,
            foregroundColor: CampusColors.onAmber,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(CampusRadius.md),
            ),
            textStyle: CampusTextStyles.buttonLG(),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: CampusColors.amber,
            side: const BorderSide(color: CampusColors.amber, width: 1.5),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(CampusRadius.md),
            ),
            textStyle: CampusTextStyles.buttonLG(),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: CampusColors.amber,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            textStyle: CampusTextStyles.buttonMD(),
          ),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: CampusColors.surfaceVariant,
          selectedColor: CampusColors.amberContainer,
          labelStyle: CampusTextStyles.labelLG(color: CampusColors.textSecondary),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          shape: const StadiumBorder(),
          side: const BorderSide(color: CampusColors.border),
        ),
        dividerTheme: const DividerThemeData(
          color: CampusColors.divider,
          thickness: 1,
          space: 1,
        ),
        iconTheme: const IconThemeData(
          color: CampusColors.textSecondary,
          size: 22,
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: CampusColors.amber,
          foregroundColor: CampusColors.onAmber,
          elevation: 4,
          shape: const CircleBorder(),
        ),
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: CupertinoPageTransitionsBuilder(),
            TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
            TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
            TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
            TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
          },
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: CampusColors.textPrimary,
          contentTextStyle: CampusTextStyles.bodyMD(color: Colors.white),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
          behavior: SnackBarBehavior.floating,
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: CampusColors.surface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          elevation: 0,
        ),
        switchTheme: SwitchThemeData(
          thumbColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return CampusColors.onAmber;
            return CampusColors.textTertiary;
          }),
          trackColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return CampusColors.amber;
            return CampusColors.surfaceVariant;
          }),
        ),
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: CampusColors.amber,
        ),
        extensions: const [
          PlazaThemeExtension(
            accent: CampusColors.amber,
            textSecondary: CampusColors.textSecondary,
            bg: CampusColors.background,
            surfaceColor: CampusColors.surface,
            borderColor: CampusColors.border,
            accentSoft: CampusColors.amberContainer,
            surfaceAlt: CampusColors.surfaceVariant,
            shadowColor: Color(0x141A1512),
            success: CampusColors.success,
            warning: CampusColors.warning,
            info: CampusColors.info,
          ),
        ],
      );

  // ── Dark Theme ────────────────────────────────────────────────────────────

  static ThemeData get dark => ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: CampusColors.backgroundDark,
        colorScheme: const ColorScheme.dark(
          primary: CampusColors.amberLight,
          onPrimary: Color(0xFF1A1512),
          primaryContainer: Color(0xFF3D2800),
          onPrimaryContainer: CampusColors.amberLight,
          secondary: CampusColors.amberLight,
          onSecondary: Color(0xFF1A1512),
          surface: CampusColors.surfaceDark,
          onSurface: CampusColors.textPrimaryDark,
          surfaceContainerHighest: CampusColors.surfaceVariantDark,
          onSurfaceVariant: CampusColors.textSecondaryDark,
          outline: CampusColors.borderDark,
          outlineVariant: CampusColors.dividerDark,
          error: CampusColors.error,
          onError: Colors.white,
          shadow: Color(0x40000000),
        ),
        textTheme: _buildTextTheme(Brightness.dark),
        appBarTheme: AppBarTheme(
          backgroundColor: CampusColors.backgroundDark,
          foregroundColor: CampusColors.textPrimaryDark,
          elevation: 0,
          scrolledUnderElevation: 1,
          shadowColor: CampusColors.borderDark,
          surfaceTintColor: Colors.transparent,
          centerTitle: false,
          titleTextStyle: CampusTextStyles.headingXL(color: CampusColors.textPrimaryDark),
          iconTheme: const IconThemeData(color: CampusColors.textPrimaryDark, size: 24),
          systemOverlayStyle: SystemUiOverlayStyle.light,
        ),
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: CampusColors.surfaceDark,
          selectedItemColor: CampusColors.amberLight,
          unselectedItemColor: CampusColors.textTertiaryDark,
          elevation: 0,
          type: BottomNavigationBarType.fixed,
          showSelectedLabels: true,
          showUnselectedLabels: true,
          selectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          unselectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
        ),
        cardTheme: CardThemeData(
          color: CampusColors.surfaceDark,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CampusRadius.lg),
            side: const BorderSide(color: CampusColors.borderDark, width: 1),
          ),
          margin: EdgeInsets.zero,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: CampusColors.surfaceVariantDark,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(CampusRadius.md),
            borderSide: const BorderSide(color: CampusColors.borderDark),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(CampusRadius.md),
            borderSide: const BorderSide(color: CampusColors.borderDark),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(CampusRadius.md),
            borderSide: const BorderSide(color: CampusColors.amberLight, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(CampusRadius.md),
            borderSide: const BorderSide(color: CampusColors.error),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          hintStyle: CampusTextStyles.bodyMD(color: CampusColors.textDisabledDark),
          labelStyle: CampusTextStyles.bodyMD(color: CampusColors.textSecondaryDark),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: CampusColors.amberLight,
            foregroundColor: const Color(0xFF1A1512),
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(CampusRadius.md),
            ),
            textStyle: CampusTextStyles.buttonLG(),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: CampusColors.amberLight,
            side: const BorderSide(color: CampusColors.amberLight, width: 1.5),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(CampusRadius.md),
            ),
            textStyle: CampusTextStyles.buttonLG(),
          ),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: CampusColors.surfaceVariantDark,
          selectedColor: const Color(0xFF3D2800),
          labelStyle: CampusTextStyles.labelLG(color: CampusColors.textSecondaryDark),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          shape: const StadiumBorder(),
          side: const BorderSide(color: CampusColors.borderDark),
        ),
        dividerTheme: const DividerThemeData(
          color: CampusColors.dividerDark,
          thickness: 1,
          space: 1,
        ),
        iconTheme: const IconThemeData(
          color: CampusColors.textSecondaryDark,
          size: 22,
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: CampusColors.amberLight,
          foregroundColor: const Color(0xFF1A1512),
          elevation: 8,
          shape: const CircleBorder(),
        ),
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: CupertinoPageTransitionsBuilder(),
            TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
            TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
            TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
            TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
          },
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: CampusColors.surfaceVariantDark,
          contentTextStyle: CampusTextStyles.bodyMD(color: CampusColors.textPrimaryDark),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
          behavior: SnackBarBehavior.floating,
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: CampusColors.surfaceDark,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          elevation: 0,
        ),
        switchTheme: SwitchThemeData(
          thumbColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return const Color(0xFF1A1512);
            return CampusColors.textTertiaryDark;
          }),
          trackColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return CampusColors.amberLight;
            return CampusColors.surfaceVariantDark;
          }),
        ),
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: CampusColors.amberLight,
        ),
        extensions: const [
          PlazaThemeExtension(
            accent: CampusColors.amberLight,
            textSecondary: CampusColors.textSecondaryDark,
            bg: CampusColors.backgroundDark,
            surfaceColor: CampusColors.surfaceDark,
            borderColor: CampusColors.borderDark,
            accentSoft: Color(0xFF3D2800),
            surfaceAlt: CampusColors.surfaceVariantDark,
            shadowColor: Color(0x40000000),
            success: CampusColors.success,
            warning: CampusColors.warning,
            info: CampusColors.info,
          ),
        ],
      );

  // ── Shared Text Theme ─────────────────────────────────────────────────────

  static TextTheme _buildTextTheme(Brightness brightness) {
    final bool isDark = brightness == Brightness.dark;
    final Color primary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final Color secondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return GoogleFonts.dmSansTextTheme().copyWith(
      displayLarge: CampusTextStyles.displayXL(color: primary),
      displayMedium: CampusTextStyles.displayLG(color: primary),
      displaySmall: CampusTextStyles.displayMD(color: primary),
      headlineLarge: CampusTextStyles.headingXL(color: primary),
      headlineMedium: CampusTextStyles.headingLG(color: primary),
      headlineSmall: CampusTextStyles.headingMD(color: primary),
      titleLarge: CampusTextStyles.headingMD(color: primary),
      titleMedium: CampusTextStyles.headingSM(color: primary),
      titleSmall: CampusTextStyles.labelLG(color: primary),
      bodyLarge: CampusTextStyles.bodyLG(color: primary),
      bodyMedium: CampusTextStyles.bodyMD(color: secondary),
      bodySmall: CampusTextStyles.bodySM(color: secondary),
      labelLarge: CampusTextStyles.buttonLG(color: primary),
      labelMedium: CampusTextStyles.labelLG(color: secondary),
      labelSmall: CampusTextStyles.labelMD(color: secondary),
    );
  }
}

/// Custom theme extension for Plaza design tokens (backward compatibility).
@immutable
class PlazaThemeExtension extends ThemeExtension<PlazaThemeExtension> {
  const PlazaThemeExtension({
    required this.accent,
    required this.textSecondary,
    required this.bg,
    required this.surfaceColor,
    required this.borderColor,
    this.accentSoft,
    this.surfaceAlt,
    this.shadowColor,
    this.success = CampusColors.success,
    this.warning = CampusColors.warning,
    this.info = CampusColors.info,
  });

  final Color accent;
  final Color textSecondary;
  final Color bg;
  final Color surfaceColor;
  final Color borderColor;
  final Color? accentSoft;
  final Color? surfaceAlt;
  final Color? shadowColor;
  final Color success;
  final Color warning;
  final Color info;

  /// Soft tinted surface for highlighted pills/banners (falls back to accent).
  Color get accentSoftColor => accentSoft ?? accent;

  /// Alternate surface for wells, skeleton bases, section fills.
  Color get surfaceAltColor => surfaceAlt ?? surfaceColor;

  /// Standard soft card shadow color.
  Color get cardShadow =>
      shadowColor ??
      (bg.computeLuminance() > 0.5
          ? const Color(0x141A1512)
          : const Color(0x40000000));

  @override
  PlazaThemeExtension copyWith({
    Color? accent,
    Color? textSecondary,
    Color? bg,
    Color? surfaceColor,
    Color? borderColor,
    Color? accentSoft,
    Color? surfaceAlt,
    Color? shadowColor,
    Color? success,
    Color? warning,
    Color? info,
  }) {
    return PlazaThemeExtension(
      accent: accent ?? this.accent,
      textSecondary: textSecondary ?? this.textSecondary,
      bg: bg ?? this.bg,
      surfaceColor: surfaceColor ?? this.surfaceColor,
      borderColor: borderColor ?? this.borderColor,
      accentSoft: accentSoft ?? this.accentSoft,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      shadowColor: shadowColor ?? this.shadowColor,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      info: info ?? this.info,
    );
  }

  @override
  PlazaThemeExtension lerp(PlazaThemeExtension? other, double t) {
    if (other is! PlazaThemeExtension) return this;
    return PlazaThemeExtension(
      accent: Color.lerp(accent, other.accent, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      bg: Color.lerp(bg, other.bg, t)!,
      surfaceColor: Color.lerp(surfaceColor, other.surfaceColor, t)!,
      borderColor: Color.lerp(borderColor, other.borderColor, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t),
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t),
      shadowColor: Color.lerp(shadowColor, other.shadowColor, t),
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      info: Color.lerp(info, other.info, t)!,
    );
  }
}

/// Convenient extension to access PlazaThemeExtension from BuildContext.
extension PlazaThemeX on BuildContext {
  PlazaThemeExtension get plaza =>
      Theme.of(this).extension<PlazaThemeExtension>()!;
}
