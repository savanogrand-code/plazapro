/// The typed text of an exam paper, as the AI or a person wrote it.
library;

final unclearMark = RegExp(r'\[unclear\]', caseSensitive: false);
int unclearCount(String text) => unclearMark.allMatches(text).length;

/// Where two readings of the photo differ: "[check: 10⁻³ ¦ 10⁻¹]". A person picks one.
final checkMark = RegExp(r'\[check: ([^\]\n]*?) ¦ ([^\]\n]*?)\]');

/// Places still to settle, damaged marks included.
int checkCount(String text) => RegExp(r'\[check\b|¦').allMatches(text.replaceAll(checkMark, '¦')).length;

/// A side of a mark as it goes into the paper: "?" is a word that reading couldn't make out.
String checkChoice(String side) => side == 'nothing'
    ? ''
    : side.replaceAll('↵ ', '\n').replaceAll('⟦', '[').replaceAll('⟧', ']').replaceAll(RegExp(r'(?<!\S)\?(?!\S)'), '[unclear]');

/// Numbers, powers, signs and formulas, where one wrong character changes the answer.
final exactPart = RegExp(r'\S*[0-9⁰¹²³⁴-ⁿ₀-ₜ×÷±√∫∑=<>≤≥≠π°^]\S*');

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

/// The typed words of a paper, cut into its questions. "2(a)" and "2(b)" are separate ones.
/// Words before the first question, such as the instructions, come first on their own.
List<String> splitQuestions(String text) {
  final out = <String>[];
  for (final line in text.trim().split('\n')) {
    if (out.isEmpty || questionNumber(line).isNotEmpty || RegExp(r'^\s*section\b', caseSensitive: false).hasMatch(line)) {
      if (line.trim().isNotEmpty) out.add(line.trim());
    } else {
      out.last = '${out.last}\n${line.trimRight()}';
    }
  }
  return [for (final q in out) q.trim()];
}
