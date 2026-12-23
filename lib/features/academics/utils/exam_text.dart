/// The typed text of an exam paper, as the AI or a person wrote it.
library;

final unclearMark = RegExp(r'\[unclear\]', caseSensitive: false);
int unclearCount(String text) => unclearMark.allMatches(text).length;

/// The number a saved question starts with: "4" or "4(a)". Empty when it has none.
String questionNumber(String line) {
  final m = RegExp(r'^(\d{1,3})\s*(?:\(([a-z]{1,3})\)|[.):](?!\d))').firstMatch(line.trim());
  return m == null ? '' : '${m[1]}${m[2] == null ? '' : '(${m[2]})'}';
}

/// A drawing on one of the photos. The words point to it with "[Drawing 1: ...]".
class PaperDrawing {
  const PaperDrawing({required this.n, required this.photo, required this.box});

  final int n;

  /// Which photo, counting from 1.
  final int photo;

  /// Top, left, bottom, right, from 0 to 1000.
  final List<double> box;

  static List<PaperDrawing> list(Object? json) => [
        for (final d in json is List ? json : const [])
          if (d is Map && d['n'] is num && d['photo'] is num && d['box'] is List && (d['box'] as List).length == 4 && (d['box'] as List).every((v) => v is num))
            PaperDrawing(n: (d['n'] as num).toInt(), photo: (d['photo'] as num).toInt(), box: [for (final v in d['box'] as List) (v as num).toDouble()]),
      ];

  Map<String, dynamic> toJson() => {'n': n, 'photo': photo, 'box': [for (final v in box) v.round()]};
}

final drawingMark = RegExp(r'\[(?:drawing|diagram|figure|graph|map)\s*(\d*)[^\]\n]*\]', caseSensitive: false);

/// Drawings the words mention that have no picture yet.
int drawingsWithoutPicture(String text, List<PaperDrawing> drawings) =>
    drawingMark.allMatches(text).where((m) => !drawings.any((d) => '${d.n}' == m[1])).length;
