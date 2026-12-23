import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../utils/exam_text.dart';

/// Small raised and lowered signs such as ⁻ and ₂, which many fonts lack.
const _maths = ['PlazaMaths'];

typedef CheckedPaper = ({String text, List<PaperDrawing> drawings});

/// Shows the photos beside the words the AI typed out, so a person can correct them.
/// Drawings are boxes on the photo, which can be moved, added or removed.
/// Gives back the corrected paper, or null when the person goes back.
class CheckPaperScreen extends StatefulWidget {
  const CheckPaperScreen({super.key, required this.photos, required this.text, this.drawings = const [], this.doneLabel = "It's correct", this.blurry = false, this.readTwice = true, this.drawingsChecked = false});

  final List<Uint8List> photos;
  final String text;
  final List<PaperDrawing> drawings;
  final String doneLabel;

  /// The photos are blurry, so the words need more care.
  final bool blurry;

  /// The AI read the paper twice and marked the differences.
  final bool readTwice;

  /// This person already confirmed the drawings.
  final bool drawingsChecked;

  static Future<CheckedPaper?> open(
    BuildContext context, {
    required List<Uint8List> photos,
    required String text,
    List<PaperDrawing> drawings = const [],
    String doneLabel = "It's correct",
    bool blurry = false,
    bool readTwice = true,
    bool drawingsChecked = false,
  }) =>
      Navigator.of(context, rootNavigator: true).push<CheckedPaper>(
        MaterialPageRoute(fullscreenDialog: true, builder: (_) => CheckPaperScreen(photos: photos, text: text, drawings: drawings, doneLabel: doneLabel, blurry: blurry, readTwice: readTwice, drawingsChecked: drawingsChecked)),
      );

  @override
  State<CheckPaperScreen> createState() => _CheckPaperScreenState();
}

class _CheckPaperScreenState extends State<CheckPaperScreen> {
  late final _text = _PaperText(text: widget.text);
  final _focus = FocusNode();
  final _pages = PageController();
  int _page = 0;
  late List<PaperDrawing> _drawings = [...widget.drawings];
  bool _boxes = false;
  bool _moved = false;
  /// Drawings this person has seen whole.
  late final Set<int> _whole = {if (widget.drawingsChecked) for (final d in widget.drawings) d.n};
  late final List<Future<double>> _shapes = [
    for (final p in widget.photos)
      decodeImageFromList(p).then((i) {
        final shape = i.width / i.height;
        i.dispose();
        return shape;
      }),
  ];

  void _addDrawing() {
    final marks = [for (final m in drawingMark.allMatches(_text.text)) int.tryParse(m[1]!) ?? 0];
    // A drawing the words already mention comes first
    final waiting = marks.where((n) => n > 0 && !_drawings.any((d) => d.n == n)).firstOrNull;
    final n = waiting ?? [0, ..._drawings.map((d) => d.n), ...marks].reduce(max) + 1;
    setState(() {
      _boxes = _moved = true;
      _drawings.add(PaperDrawing(n: n, photo: _page + 1, box: const [350, 250, 650, 750]));
    });
    if (waiting != null) return;
    // On a line of its own, after the line being typed
    final t = _text.text, from = _text.selection.isValid ? _text.selection.end : t.length;
    final at = t.indexOf('\n', from) < 0 ? t.length : t.indexOf('\n', from);
    final mark = '\n[Drawing $n]';
    _text.value = TextEditingValue(text: t.replaceRange(at, at, mark), selection: TextSelection.collapsed(offset: at + mark.length));
  }

  void _removeDrawing(int n) {
    setState(() {
      _moved = true;
      _drawings.removeWhere((d) => d.n == n);
      _whole.remove(n);
    });
    final mark = drawingMark.allMatches(_text.text).where((m) => m[1] == '$n').firstOrNull;
    if (mark != null) _text.text = _text.text.replaceRange(mark.start, mark.end, '').replaceAll(RegExp(r'\n{3,}'), '\n\n');
  }

  void _moveCorner(PaperDrawing d, Offset by, Size size, {required bool first}) => setState(() {
        _moved = true;
        _whole.remove(d.n);
        final b = [...d.box], i = first ? 0 : 2;
        b[i] = (b[i] + by.dy / size.height * 1000).clamp(first ? 0 : b[0] + 30, first ? b[2] - 30 : 1000);
        b[i + 1] = (b[i + 1] + by.dx / size.width * 1000).clamp(first ? 0 : b[1] + 30, first ? b[3] - 30 : 1000);
        _drawings = [for (final x in _drawings) x.n == d.n ? PaperDrawing(n: d.n, photo: d.photo, box: b) : x];
      });

  Widget _corner(PaperDrawing d, Size size, {required bool first}) => Positioned(
        left: (first ? d.box[1] : d.box[3]) / 1000 * size.width - 22,
        top: (first ? d.box[0] : d.box[2]) / 1000 * size.height - 22,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.down, // follow the finger from where it landed
          onPanUpdate: (e) => _moveCorner(d, e.delta, size, first: first),
          child: Semantics(
            label: 'Drawing ${d.n}, ${first ? 'top left' : 'bottom right'} corner',
            child: const SizedBox.square(
              dimension: 44,
              child: Center(child: DecoratedBox(decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.fromBorderSide(BorderSide(color: Colors.deepOrange, width: 4))), child: SizedBox.square(dimension: 20))),
            ),
          ),
        ),
      );

  Widget _photo(int i) => FutureBuilder(
        future: _shapes[i],
        builder: (_, shape) => Center(
          child: AspectRatio(
            aspectRatio: shape.data ?? 0.75,
            child: LayoutBuilder(
              builder: (_, c) {
                final size = c.biggest;
                final mine = [for (final d in _drawings) if (d.photo == i + 1) d];
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(child: Image.memory(widget.photos[i], fit: BoxFit.fill, semanticLabel: 'Photo ${i + 1} of the paper')),
                    for (final d in mine)
                      Positioned(
                        left: d.box[1] / 1000 * size.width,
                        top: d.box[0] / 1000 * size.height,
                        width: (d.box[3] - d.box[1]) / 1000 * size.width,
                        height: (d.box[2] - d.box[0]) / 1000 * size.height,
                        child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(border: Border.all(color: Colors.deepOrange, width: 2)))),
                      ),
                    if (_boxes)
                      for (final d in mine) ...[
                        _corner(d, size, first: true),
                        _corner(d, size, first: false),
                        Positioned(
                          left: d.box[3] / 1000 * size.width - 40,
                          top: d.box[0] / 1000 * size.height,
                          child: IconButton.filled(
                            tooltip: 'Remove drawing ${d.n}',
                            style: IconButton.styleFrom(backgroundColor: Colors.deepOrange, minimumSize: const Size(36, 36), padding: EdgeInsets.zero),
                            onPressed: () => _removeDrawing(d.n),
                            icon: const Icon(Icons.close_rounded, size: 18, color: Colors.white),
                          ),
                        ),
                      ],
                  ],
                );
              },
            ),
          ),
        ),
      );

  static const _signs = ['[unclear]', '²', '³', '⁺', '⁻', '⁻¹', '₂', '₃', '₄', '√', '×', '÷', '±', '≤', '≥', '≠', '∫', '∑', 'π', 'θ', 'Δ', '°', '→', '₦'];

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    _pages.dispose();
    super.dispose();
  }

  late final Widget _symbols = SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final s in _signs)
                TextButton(
                  onPressed: () => _insert(s),
                  style: TextButton.styleFrom(minimumSize: const Size(44, 44), padding: const EdgeInsets.symmetric(horizontal: 10)),
                  child: Text(s, style: TextStyle(fontSize: s.length > 2 ? 13 : 17, fontFamilyFallback: _maths)),
                ),
            ],
          ),
        );

  /// Both readings can be wrong, so the person can write what the photo really says.
  Future<String?> _typeOwn(RegExpMatch m) async {
    final own = TextEditingController(text: checkChoice(m[1] == 'nothing' || m[1] == '?' ? m[2]! : m[1]!).replaceAll('[unclear]', ''));
    own.selection = TextSelection(baseOffset: 0, extentOffset: own.text.length);
    final done = await showDialog<String>(
      context: context,
      barrierColor: Colors.black26, // the photo stays readable beside or above it
      builder: (ctx) => AlertDialog(
        alignment: MediaQuery.sizeOf(ctx).width >= 800 ? Alignment.bottomRight : Alignment.bottomCenter,
        title: const Text('What does the photo say?'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: own,
                autofocus: true,
                maxLines: null,
                style: const TextStyle(fontSize: 18, fontFamilyFallback: _maths),
                decoration: const InputDecoration(labelText: 'Type it here', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: SingleChildScrollView(
                  child: Wrap(
                    children: [
                      for (final sign in ['×', '÷', '±', '√', 'π', '°', ...'⁺⁻⁰¹²³⁴⁵⁶⁷⁸⁹₀₁₂₃₄₅₆₇₈₉'.split('')])
                        TextButton(
                          onPressed: () {
                            final at = own.selection, end = own.text.length;
                            final from = at.isValid ? at.start : end, to = at.isValid ? at.end : end;
                            own.value = TextEditingValue(text: own.text.replaceRange(from, to, sign), selection: TextSelection.collapsed(offset: from + sign.length));
                          },
                          style: TextButton.styleFrom(minimumSize: const Size(40, 40), padding: EdgeInsets.zero),
                          child: Text.rich(
                            TextSpan(children: [
                              // The x shows which signs are raised and which are lowered
                              if (!'×÷±√π°'.contains(sign)) TextSpan(text: 'x', style: TextStyle(color: Theme.of(ctx).disabledColor)),
                              TextSpan(text: sign),
                            ]),
                            style: const TextStyle(fontSize: 18, fontFamilyFallback: _maths),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ValueListenableBuilder(
            valueListenable: own,
            builder: (_, v, _) => FilledButton(onPressed: v.text.trim().isEmpty ? null : () => Navigator.pop(ctx, v.text.trim()), child: const Text('Use this')),
          ),
        ],
      ),
    );
    Future.delayed(const Duration(seconds: 1), own.dispose); // after the closing animation
    return done;
  }

  /// The two readings, to choose from.
  Widget _choices(RegExpMatch m) => Container(
        width: double.infinity,
        color: Colors.orange.withValues(alpha: 0.16),
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(child: Text('What does the photo say?', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
                TextButton.icon(
                  onPressed: () async {
                    final own = await _typeOwn(m);
                    if (own != null && mounted) _pick(m, own);
                  },
                  icon: const Icon(Icons.edit_rounded, size: 16),
                  label: const Text('Type my own'),
                  style: TextButton.styleFrom(minimumSize: const Size(0, 36), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                ),
              ],
            ),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height < 700 ? 56 : 150),
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final side in {m[1]!, m[2]!})
                      if (side != '?')
                        FilledButton.tonal(
                          onPressed: () => _pick(m, checkChoice(side)),
                          child: Text(side == 'nothing' ? 'Nothing there' : checkChoice(side).trim(), style: const TextStyle(fontSize: 16, fontFamilyFallback: _maths)),
                        ),
                    OutlinedButton(onPressed: () => _pick(m, '[unclear]'), child: const Text("Can't tell")),
                  ],
                ),
              ),
            ),
          ],
        ),
      );

  void _insert(String sign) {
    final at = _text.selection;
    final start = at.isValid ? at.start : _text.text.length, end = at.isValid ? at.end : start;
    _text.value = TextEditingValue(text: _text.text.replaceRange(start, end, sign), selection: TextSelection.collapsed(offset: start + sign.length));
    _focus.requestFocus();
  }

  void _select(int start, int end) {
    _focus.requestFocus();
    _text.selection = TextSelection(baseOffset: start, extentOffset: end);
  }

  void _nextUnclear(RegExp mark) {
    final all = mark.allMatches(_text.text).toList();
    if (all.isEmpty) return;
    final from = _text.selection.isValid ? _text.selection.end : 0;
    final next = all.firstWhere((m) => m.start >= from, orElse: () => all.first);
    _select(next.start, next.end);
  }

  /// The place the cursor is in where the two readings differ.
  RegExpMatch? get _open {
    final at = _text.selection;
    return at.isValid ? checkMark.allMatches(_text.text).where((m) => at.start >= m.start && at.end <= m.end).firstOrNull : null;
  }

  void _pick(RegExpMatch m, String choice) {
    final text = _text.text;
    // Choosing "nothing" also takes away the space before it
    final start = choice.isEmpty && m.start > 0 && text[m.start - 1] == ' ' ? m.start - 1 : m.start;
    _text.value = TextEditingValue(text: text.replaceRange(start, m.end, choice), selection: TextSelection.collapsed(offset: start + choice.length));
    if (checkMark.hasMatch(_text.text)) _nextUnclear(checkMark);
  }

  /// Shows a drawing with what is around its box, so a missing label is easy to see.
  Future<void> _lookAt(PaperDrawing d) async {
    if (d.photo > widget.photos.length) return;
    final photo = await decodeImageFromList(widget.photos[d.photo - 1]);
    if (!mounted) return photo.dispose();
    final whole = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Drawing ${d.n}: is it whole?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(width: 520, height: min(MediaQuery.sizeOf(ctx).width < 500 ? 220 : 360, MediaQuery.sizeOf(ctx).height * 0.4), child: CustomPaint(painter: _CropPainter(photo, d.box))),
              const SizedBox(height: 12),
              const Text('Only the bright part goes on the paper. Every line, letter, label and caption must be inside, and no question text.'),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Move the box')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text("Yes, it's whole")),
        ],
      ),
    );
    Future.delayed(const Duration(seconds: 1), photo.dispose); // after the closing animation
    if (whole == null || !mounted) return;
    if (_page != d.photo - 1) _pages.jumpToPage(d.photo - 1);
    setState(() {
      whole ? _whole.add(d.n) : _whole.remove(d.n);
      _boxes = !whole;
    });
  }

  /// What still has to be done before the paper can go on, and how to get there. Null when all is settled.
  ({String text, String label, VoidCallback go})? get _todo {
    final text = _text.text, checks = checkCount(text), bare = drawingsWithoutPicture(text, _drawings);
    if (checks > 0) {
      return (
        text: _open != null ? '$checks to settle.' : '$checks ${checks == 1 ? 'place is' : 'places are'} not certain: the AI read ${checks == 1 ? 'it' : 'them'} in two ways. Look at the photo and choose.',
        label: 'Show next',
        go: () => _nextUnclear(checkMark.hasMatch(text) ? checkMark : RegExp(r'\[check\b|¦')),
      );
    }
    if (bare > 0) {
      return (
        text: '$bare ${bare == 1 ? 'drawing has' : 'drawings have'} no picture. Tap Add and put the box around it, or delete its line.',
        label: 'Show',
        go: () {
          setState(() => _boxes = true);
          final m = drawingMark.allMatches(text).firstWhere((m) => !_drawings.any((d) => '${d.n}' == m[1]));
          _select(m.start, m.end);
        },
      );
    }
    final next = _drawings.where((d) => !_whole.contains(d.n)).firstOrNull;
    if (next == null) return null;
    return (text: 'Check that drawing ${next.n} is whole: nothing cut off, and no question text in it.', label: 'Check', go: () => _lookAt(next));
  }

  Future<void> _leave() async {
    if (_text.text == widget.text && !_moved) return Navigator.pop(context);
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave without saving?'),
        content: const Text('Your corrections will be lost.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Leave')),
          FilledButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep editing')),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 800;
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;

    final photos = Stack(
      children: [
        Container(
          color: Colors.black,
          child: PageView.builder(
            controller: _pages,
            physics: _boxes ? const NeverScrollableScrollPhysics() : null, // dragging moves a corner instead
            itemCount: widget.photos.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) => InteractiveViewer(
              maxScale: 6,
              panEnabled: !_boxes,
              child: _photo(i),
            ),
          ),
        ),
        Positioned(
          top: 6,
          right: 6,
          child: Row(
            children: [
              if (_boxes) FilledButton.tonalIcon(onPressed: _addDrawing, icon: const Icon(Icons.add_rounded, size: 18), label: const Text('Add')),
              const SizedBox(width: 6),
              FilledButton.tonalIcon(
                onPressed: () {
                  setState(() => _boxes = !_boxes);
                  final next = _boxes ? null : _drawings.where((d) => d.photo == _page + 1 && !_whole.contains(d.n)).firstOrNull;
                  if (next != null) _lookAt(next); // moved or new: look at the result
                },
                icon: Icon(_boxes ? Icons.check_rounded : Icons.crop_rounded, size: 18),
                label: Text(_boxes ? 'Done' : 'Drawings (${_drawings.length})'),
              ),
            ],
          ),
        ),
        if (widget.photos.length > 1)
          Positioned(
            left: 0,
            right: 0,
            bottom: 6,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filledTonal(
                  tooltip: 'Previous photo',
                  onPressed: _page == 0 ? null : () => _pages.previousPage(duration: const Duration(milliseconds: 200), curve: Curves.easeOut),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text('${_page + 1} of ${widget.photos.length}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, shadows: [Shadow(blurRadius: 6)])),
                ),
                IconButton.filledTonal(
                  tooltip: 'Next photo',
                  onPressed: _page == widget.photos.length - 1 ? null : () => _pages.nextPage(duration: const Duration(milliseconds: 200), curve: Curves.easeOut),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
          ),
      ],
    );

    final words = Column(
      children: [
        ValueListenableBuilder(
          valueListenable: _text,
          builder: (_, value, _) {
            final n = unclearCount(value.text), todo = _todo;
            return Container(
              width: double.infinity,
              color: n > 0 || todo != null ? Colors.orange.withValues(alpha: 0.16) : scheme.surfaceContainerHighest,
              padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      [
                        if (widget.blurry && _open == null) 'This photo is blurry.',
                        if (!widget.readTwice && _open == null) 'The AI read this paper only once.',
                        todo?.text ?? (n > 0 ? "The AI couldn't read $n ${n == 1 ? 'word' : 'words'}. Look at the photo and type ${n == 1 ? 'it' : 'them'} in." : 'Compare every highlighted number and formula with the photo.'),
                      ].join(' '),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (todo != null)
                    TextButton(onPressed: todo.go, child: Text(todo.label))
                  else if (n > 0)
                    TextButton(onPressed: () => _nextUnclear(unclearMark), child: const Text('Show next'))
                  else
                    const SizedBox(height: 40),
                ],
              ),
            );
          },
        ),
        Expanded(
          child: ValueListenableBuilder(
            valueListenable: _text,
            builder: (_, _, _) => TextField(
            readOnly: !kIsWeb && _open != null, // no keyboard while choosing; the web text box can't switch while in use
            controller: _text,
            focusNode: _focus,
            maxLines: null,
            expands: true,
            maxLength: 60000,
            keyboardType: TextInputType.multiline,
            textAlignVertical: TextAlignVertical.top,
            style: const TextStyle(fontSize: 15, height: 1.5, fontFamilyFallback: _maths),
            decoration: const InputDecoration(
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              counterText: '',
              contentPadding: EdgeInsets.all(16),
              hintText: 'Type the questions, one per line',
            ),
          ),
          ),
        ),
        ValueListenableBuilder(
          valueListenable: _text,
          builder: (_, _, _) {
            final m = _open;
            return m == null ? _symbols : _choices(m);
          },
        ),
      ],
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.close_rounded), tooltip: 'Close', onPressed: _leave),
          title: const Text('Check the questions'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: ValueListenableBuilder(
                valueListenable: _text,
                builder: (_, value, _) => FilledButton(
                  onPressed: value.text.trim().isEmpty
                      ? null
                      : () {
                          final todo = _todo;
                          if (todo != null) return todo.go(); // the bar above the words says what is left
                          Navigator.pop<CheckedPaper>(context, (text: value.text.trim(), drawings: _drawings));
                        },
                  child: Text(widget.doneLabel),
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: wide
              ? Row(children: [Expanded(child: photos), Expanded(child: words)])
              : Column(
                  children: [
                    // Leave room for the words while the keyboard is up
                    SizedBox(height: size.height * (typing ? 0.18 : size.height < 700 ? 0.32 : 0.38), width: double.infinity, child: photos),
                    Expanded(child: words),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Highlights numbers and formulas, and more strongly what isn't settled yet.
class _PaperText extends TextEditingController {
  _PaperText({super.text});

  static final _parts = RegExp('(${checkMark.pattern}|\\[unclear\\])|(${drawingMark.pattern})|${exactPart.pattern}', caseSensitive: false);

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    final parts = <TextSpan>[];
    var at = 0;
    for (final m in _parts.allMatches(text)) {
      if (m.start > at) parts.add(TextSpan(text: text.substring(at, m.start)));
      final open = m[1] != null, drawing = m[4] != null;
      parts.add(TextSpan(
        text: m[0],
        style: drawing ? const TextStyle(fontStyle: FontStyle.italic) : TextStyle(backgroundColor: open ? Colors.orange.withValues(alpha: 0.55) : Colors.yellow.withValues(alpha: 0.35)),
      ));
      at = m.end;
    }
    parts.add(TextSpan(text: text.substring(at)));
    return TextSpan(style: style, children: parts);
  }
}

/// A drawing's box with the photo around it dimmed.
class _CropPainter extends CustomPainter {
  _CropPainter(this.photo, this.box);

  final ui.Image photo;
  final List<double> box;

  @override
  void paint(Canvas canvas, Size size) {
    final w = photo.width / 1000, h = photo.height / 1000;
    final crop = Rect.fromLTRB(box[1] * w, box[0] * h, box[3] * w, box[2] * h);
    final around = crop.inflate(80 * w).intersect(Rect.fromLTWH(0, 0, photo.width.toDouble(), photo.height.toDouble()));
    final scale = min(size.width / around.width, size.height / around.height);
    final to = Alignment.center.inscribe(around.size * scale, Offset.zero & size);
    canvas.drawImageRect(photo, around, to, Paint()..filterQuality = FilterQuality.medium);
    final bright = Rect.fromLTWH(to.left + (crop.left - around.left) * scale, to.top + (crop.top - around.top) * scale, crop.width * scale, crop.height * scale);
    canvas.drawPath(Path()..fillType = PathFillType.evenOdd..addRect(to)..addRect(bright), Paint()..color = Colors.black.withValues(alpha: 0.55));
    canvas.drawRect(bright, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = Colors.deepOrange);
  }

  @override
  bool shouldRepaint(_CropPainter old) => old.photo != photo || old.box != box;
}
