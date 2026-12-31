import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../motion/moves.dart' show dip;
import 'tokens.dart';

/// Extra semantic colours that Material's ColorScheme doesn't cover.
@immutable
class PlazaColors extends ThemeExtension<PlazaColors> {
  const PlazaColors({
    required this.muted,
    required this.line,
    required this.sunken,
    required this.accentText,
    required this.accentSoft,
    required this.verified,
    required this.verifiedSoft,
  });
  final Color muted, line, sunken, accentText, accentSoft, verified, verifiedSoft;

  static const light = PlazaColors(
    muted: PColors.inkMuted, line: PColors.line, sunken: PColors.sand,
    accentText: PColors.amberInk, accentSoft: PColors.amberSoft,
    verified: PColors.verified, verifiedSoft: PColors.verifiedSoft,
  );
  static const dark = PlazaColors(
    muted: PColors.boneMuted, line: PColors.nightLine, sunken: PColors.nightRaised,
    accentText: PColors.amberDark, accentSoft: Color(0xFF33240F),
    verified: Color(0xFF6CC28E), verifiedSoft: Color(0xFF16291D),
  );

  @override
  PlazaColors copyWith() => this;
  @override
  PlazaColors lerp(ThemeExtension<PlazaColors>? other, double t) =>
      t < .5 ? this : (other as PlazaColors? ?? this);
}

extension PlazaContext on BuildContext {
  ThemeData get theme => Theme.of(this);
  ColorScheme get colors => Theme.of(this).colorScheme;
  PlazaColors get plaza => Theme.of(this).extension<PlazaColors>()!;
  TextTheme get text => Theme.of(this).textTheme;
}

class PlazaTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final isDark = b == Brightness.dark;
    final bg = isDark ? PColors.night : PColors.cream;
    final surface = isDark ? PColors.nightSurface : PColors.paper;
    final ink = isDark ? PColors.bone : PColors.ink;
    final primary = isDark ? PColors.amberDark : PColors.amber;
    final ext = isDark ? PlazaColors.dark : PlazaColors.light;

    final scheme = ColorScheme(
      brightness: b,
      primary: primary,
      onPrimary: isDark ? PColors.night : Colors.white,
      secondary: ext.accentText,
      onSecondary: Colors.white,
      error: PColors.danger,
      onError: Colors.white,
      surface: surface,
      onSurface: ink,
      surfaceContainerHighest: ext.sunken,
      outline: ext.line,
      outlineVariant: ext.line,
    );

    final body = GoogleFonts.dmSansTextTheme().apply(bodyColor: ink, displayColor: ink);
    TextStyle serif(double size, {double height = 1.1}) =>
        GoogleFonts.instrumentSerif(fontSize: size, height: height, color: ink, letterSpacing: -0.3);

    final text = body.copyWith(
      // Serif is reserved for the brand wordmark and a few big moments.
      displayLarge: serif(44),
      displayMedium: serif(36),
      displaySmall: body.headlineSmall?.copyWith(fontSize: 26, fontWeight: FontWeight.w700, height: 1.2, letterSpacing: -0.4),
      headlineLarge: body.headlineLarge?.copyWith(fontSize: 24, fontWeight: FontWeight.w700, height: 1.2, letterSpacing: -0.4),
      headlineMedium: body.headlineMedium?.copyWith(fontSize: 21, fontWeight: FontWeight.w700, height: 1.25, letterSpacing: -0.3),
      headlineSmall: body.headlineSmall?.copyWith(fontSize: 18, fontWeight: FontWeight.w700, height: 1.3, letterSpacing: -0.2),
      titleLarge: body.titleLarge?.copyWith(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.2),
      titleMedium: body.titleMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
      titleSmall: body.titleSmall?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
      bodyLarge: body.bodyLarge?.copyWith(fontSize: 16, height: 1.5),
      bodyMedium: body.bodyMedium?.copyWith(fontSize: 14, height: 1.45),
      bodySmall: body.bodySmall?.copyWith(fontSize: 12.5, color: ext.muted),
      labelLarge: body.labelLarge?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
      labelSmall: body.labelSmall?.copyWith(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: ext.muted),
    );

    final rounded = RoundedRectangleBorder(borderRadius: PRadius.all(PRadius.md));

    return ThemeData(
      useMaterial3: true,
      brightness: b,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      textTheme: text,
      extensions: [ext],
      splashFactory: InkRipple.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: PRadius.all(PRadius.lg),
          side: BorderSide(color: ext.line),
        ),
      ),
      dividerTheme: DividerThemeData(color: ext.line, thickness: 1, space: 1),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          foregroundBuilder: dip,
          minimumSize: const Size(64, 52),
          shape: rounded,
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundBuilder: dip,
          minimumSize: const Size(64, 52),
          shape: rounded,
          foregroundColor: ink,
          side: BorderSide(color: ext.line, width: 1.2),
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: ext.accentText, textStyle: text.labelLarge),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ext.sunken,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: text.bodyMedium?.copyWith(color: ext.muted),
        border: OutlineInputBorder(borderRadius: PRadius.all(PRadius.md), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: PRadius.all(PRadius.md), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: PRadius.all(PRadius.md),
          borderSide: BorderSide(color: primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: PRadius.all(PRadius.md),
          borderSide: const BorderSide(color: PColors.danger, width: 1.2),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        height: 62,
        labelTextStyle: WidgetStateProperty.resolveWith((s) => text.labelSmall!.copyWith(
              letterSpacing: 0.2,
              color: s.contains(WidgetState.selected) ? ink : ext.muted,
            )),
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
              size: 24,
              color: s.contains(WidgetState.selected) ? ext.accentText : ext.muted,
            )),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(PRadius.xl))),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? PColors.bone : PColors.ink,
        contentTextStyle: text.bodyMedium?.copyWith(color: isDark ? PColors.ink : PColors.bone),
        shape: rounded,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: _PlazaTurn(),
        TargetPlatform.iOS: _PlazaTurn(),
        TargetPlatform.linux: _PlazaTurn(),
        TargetPlatform.macOS: _PlazaTurn(),
        TargetPlatform.windows: _PlazaTurn(),
        TargetPlatform.fuchsia: _PlazaTurn(),
      }),
    );
  }
}

/// The next page comes up a little while it fades in, and goes back down quicker. A photo that was tapped flies over it.
class _PlazaTurn extends PageTransitionsBuilder {
  const _PlazaTurn();
  @override
  Duration get transitionDuration => const Duration(milliseconds: 300);
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 220);
  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
          Animation<double> secondaryAnimation, Widget child) =>
      FadeTransition(
            opacity: CurveTween(curve: const Interval(0, .7, curve: Curves.easeOut)).animate(animation),
            child: SlideTransition(
              position: Tween(begin: MediaQuery.disableAnimationsOf(context) ? Offset.zero : const Offset(0, .045), end: Offset.zero).chain(CurveTween(curve: Curves.easeOutCubic)).animate(animation),
              child: child,
            ),
          );
}
