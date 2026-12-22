import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';

/// Google's mark on a plain button, as their branding rules ask.
class GoogleButton extends StatelessWidget {
  const GoogleButton({super.key, required this.onPressed});
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          onPressed: onPressed,
          child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox.square(dimension: 18, child: CustomPaint(painter: _GooglePainter())),
            SizedBox(width: 10),
            Flexible(child: Text('Continue with Google')),
          ]),
        ),
      );
}

class _GooglePainter extends CustomPainter {
  const _GooglePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, t = w * .2;
    final box = Rect.fromLTWH(t / 2, t / 2, w - t, w - t);
    void arc(double from, double to, int color) => canvas.drawArc(
          box,
          from * math.pi / 180,
          (to - from) * math.pi / 180,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = t
            ..color = Color(color),
        );
    arc(205, 318, 0xFFEA4335);
    arc(150, 206, 0xFFFBBC05);
    arc(48, 151, 0xFF34A853);
    arc(0, 49, 0xFF4285F4);
    canvas.drawRect(Rect.fromLTWH(w * .5, w * .4, w * .5, t), Paint()..color = const Color(0xFF4285F4));
  }

  @override
  bool shouldRepaint(_) => false;
}

class OrDivider extends StatelessWidget {
  const OrDivider({super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Row(children: [
          Expanded(child: Divider(color: context.plaza.line)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text('or use your email', style: context.text.bodySmall?.copyWith(color: context.plaza.muted)),
          ),
          Expanded(child: Divider(color: context.plaza.line)),
        ]),
      );
}

const codeLength = 6;

/// Six-digit code entry with resend. Used for email now; WhatsApp can reuse it.
class CodeEntry extends StatefulWidget {
  const CodeEntry({super.key, required this.onSubmit, required this.onResend, this.busy = false, this.hasError = false});
  final void Function(String code) onSubmit;
  final Future<bool> Function() onResend;
  final bool busy, hasError;

  @override
  State<CodeEntry> createState() => _CodeEntryState();
}

class _CodeEntryState extends State<CodeEntry> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  Timer? _timer;
  int _wait = 60;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
    _countdown();
  }

  void _countdown() {
    _timer?.cancel();
    _wait = 60;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (--_wait <= 0) t.cancel();
      setState(() {});
    });
  }

  @override
  void didUpdateWidget(CodeEntry old) {
    super.didUpdateWidget(old);
    if (widget.hasError && !old.hasError) {
      _code.clear();
      WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _focus.requestFocus() : null);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _code.text;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Stack(children: [
        ExcludeSemantics(
          child: Row(children: [
            for (var i = 0; i < codeLength; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: context.colors.surface,
                    borderRadius: PRadius.all(PRadius.md),
                    border: Border.all(
                      width: _focus.hasFocus && i == text.length ? 2 : 1,
                      color: widget.hasError
                          ? context.colors.error
                          : _focus.hasFocus && i == text.length
                              ? context.colors.primary
                              : context.plaza.line,
                    ),
                  ),
                  child: Text(i < text.length ? text[i] : '', style: context.text.headlineMedium),
                ),
              ),
            ],
          ]),
        ),
        // One real, invisible field on top: paste, autofill and screen readers work.
        Positioned.fill(
          child: Semantics(
            label: 'Six digit code',
            child: TextField(
              controller: _code,
              focusNode: _focus,
              autofocus: true,
              readOnly: widget.busy,
              showCursor: false,
              enableInteractiveSelection: false,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(codeLength)],
              style: const TextStyle(color: Colors.transparent),
              decoration: const InputDecoration(
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
              onChanged: (v) {
                setState(() {});
                if (v.length == codeLength) widget.onSubmit(v);
              },
            ),
          ),
        ),
      ]),
      const SizedBox(height: 20),
      FilledButton(
        onPressed: widget.busy || text.length < codeLength ? null : () => widget.onSubmit(text),
        child: widget.busy ? const Spinner() : const Text('Confirm'),
      ),
      const SizedBox(height: 8),
      TextButton(
        onPressed: _wait > 0 || widget.busy
            ? null
            : () async {
                if (await widget.onResend() && mounted) setState(_countdown);
              },
        child: Text(_wait > 0 ? 'Send a new code in ${_wait}s' : 'Send a new code'),
      ),
    ]);
  }
}

class Spinner extends StatelessWidget {
  const Spinner({super.key});
  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white));
}
