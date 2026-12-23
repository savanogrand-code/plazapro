import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../utils/exam_text.dart';

/// Shows the photos beside the words the AI typed out, so a person can correct them.
/// Gives back the corrected words, or null when the person goes back.
class CheckPaperScreen extends StatefulWidget {
  const CheckPaperScreen({super.key, required this.photos, required this.text});

  final List<Uint8List> photos;
  final String text;

  static Future<String?> open(BuildContext context, {required List<Uint8List> photos, required String text}) =>
      Navigator.of(context, rootNavigator: true).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => CheckPaperScreen(photos: photos, text: text)));

  @override
  State<CheckPaperScreen> createState() => _CheckPaperScreenState();
}

class _CheckPaperScreenState extends State<CheckPaperScreen> {
  late final _text = TextEditingController(text: widget.text);
  final _focus = FocusNode();
  final _pages = PageController();
  int _page = 0;

  static const _signs = ['[unclear]', '²', '³', '₂', '√', '×', '÷', '±', '≤', '≥', '≠', '∫', '∑', 'π', 'θ', 'Δ', '°', '→', '₦'];

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    _pages.dispose();
    super.dispose();
  }

  void _insert(String sign) {
    final at = _text.selection;
    final start = at.isValid ? at.start : _text.text.length, end = at.isValid ? at.end : start;
    _text.value = TextEditingValue(text: _text.text.replaceRange(start, end, sign), selection: TextSelection.collapsed(offset: start + sign.length));
    _focus.requestFocus();
  }

  void _nextUnclear() {
    final all = unclearMark.allMatches(_text.text).toList();
    if (all.isEmpty) return;
    final from = _text.selection.isValid ? _text.selection.end : 0;
    final next = all.firstWhere((m) => m.start >= from, orElse: () => all.first);
    _focus.requestFocus();
    _text.selection = TextSelection(baseOffset: next.start, extentOffset: next.end);
  }

  Future<void> _leave() async {
    if (_text.text == widget.text) return Navigator.pop(context);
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
            itemCount: widget.photos.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) => InteractiveViewer(
              maxScale: 6,
              child: Center(child: Image.memory(widget.photos[i], semanticLabel: 'Photo ${i + 1} of the paper')),
            ),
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
            final n = unclearCount(value.text);
            return Container(
              width: double.infinity,
              color: n > 0 ? Colors.orange.withValues(alpha: 0.16) : scheme.surfaceContainerHighest,
              padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      n > 0 ? "The AI couldn't read $n ${n == 1 ? 'word' : 'words'}. Look at the photo and type ${n == 1 ? 'it' : 'them'} in." : 'Compare every question with the photo. Fix anything that is wrong.',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (n > 0) TextButton(onPressed: _nextUnclear, child: const Text('Show next')) else const SizedBox(height: 40),
                ],
              ),
            );
          },
        ),
        Expanded(
          child: TextField(
            controller: _text,
            focusNode: _focus,
            maxLines: null,
            expands: true,
            maxLength: 60000,
            keyboardType: TextInputType.multiline,
            textAlignVertical: TextAlignVertical.top,
            style: const TextStyle(fontSize: 15, height: 1.5),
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
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final s in _signs)
                TextButton(
                  onPressed: () => _insert(s),
                  style: TextButton.styleFrom(minimumSize: const Size(44, 44), padding: const EdgeInsets.symmetric(horizontal: 10)),
                  child: Text(s, style: TextStyle(fontSize: s.length > 1 ? 13 : 17)),
                ),
            ],
          ),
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
                  onPressed: value.text.trim().isEmpty ? null : () => Navigator.pop(context, value.text.trim()),
                  child: const Text("It's correct"),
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
                    SizedBox(height: size.height * (typing ? 0.18 : 0.38), width: double.infinity, child: photos),
                    Expanded(child: words),
                  ],
                ),
        ),
      ),
    );
  }
}
