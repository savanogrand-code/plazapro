/// The typed text of an exam paper, as the AI or a person wrote it.
library;

final unclearMark = RegExp(r'\[unclear\]', caseSensitive: false);
int unclearCount(String text) => unclearMark.allMatches(text).length;

/// One question with its parts and options, or a heading such as "SECTION A" or the instructions.
class ExamBlock {
  const ExamBlock({required this.text, this.number = '', this.isHeading = false});
  final String text;
  final String number;
  final bool isHeading;
}

final _question = RegExp(r'^(?:Q(?:uestion)?\.?\s*)?(\d{1,3})(?:[.):]\s*|\s*(?=\([a-z]\)))(?=\S)(?!\d)', caseSensitive: false);
final _section = RegExp(r'^(section|part)\s+([A-Z]|[IVX]+|\d+|one|two|three)\b', caseSensitive: false);

/// Splits a paper into questions. Text without numbered questions (older papers hold a short outline) gives one block per line.
List<ExamBlock> examBlocks(String text) {
  final lines = [for (final l in text.split('\n')) l.trim().replaceFirst(RegExp(r'^[-*#]+\s+'), '')].where((l) => l.isNotEmpty).toList();
  if (!lines.any(_question.hasMatch)) return [for (final l in lines) if (l.length >= 5) ExamBlock(text: l)];

  final out = <ExamBlock>[];
  final held = <String>[];
  var number = '';
  void close() {
    if (held.isNotEmpty) out.add(ExamBlock(text: held.join('\n'), number: number, isHeading: number.isEmpty));
    held.clear();
    number = '';
  }

  for (final l in lines) {
    final m = _question.firstMatch(l);
    if (m != null) {
      close();
      number = m[1]!;
    } else if (_section.hasMatch(l) && l.length <= 90 && !RegExp(r'[.?]$').hasMatch(l)) {
      close();
    }
    held.add(l);
  }
  close();
  return out;
}
