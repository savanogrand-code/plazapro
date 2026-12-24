import 'package:flutter/services.dart';

/// Our own fonts that a page has asked for.
final loadingFonts = <String, Future<void>>{};

/// Loads one the first time a page needs it. Text shows in the normal font for that moment.
String _font(String family, String file) {
  loadingFonts[family] ??= (FontLoader(family)..addFont(rootBundle.load('assets/fonts/$file'))).load().catchError((_) {
    loadingFonts.remove(family); // no connection: the next page tries again
  });
  return family;
}

/// The hand-painted sign lettering.
String get rowdies => _font('Rowdies', 'Rowdies-Bold.ttf');

/// Signs such as ∑, √, ⁻ and ₂, which many fonts lack. For papers.
List<String> get mathsFonts => [_font('PlazaMaths', 'PlazaMaths.ttf')];
