import 'dart:math';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../theme/fonts.dart';
import '../theme/tokens.dart';
import 'motion.dart';

/// A big moment: a painted sign drops in and confetti goes up. It's gone in under two seconds, and everything
/// under it can be used meanwhile. Whatever it says must also be said in words on the page.
void celebrate(BuildContext context, String sign, {Color color = const Color(0xFFFFC53D)}) {
  if (still(context)) return;
  HapticFeedback.mediumImpact().ignore();
  final over = Overlay.of(context, rootOverlay: true);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => Positioned.fill(
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: _Party(sign, color, () {
            entry.remove();
            entry.dispose();
          }),
        ),
      ),
    ),
  );
  over.insert(entry);
}

class _Party extends StatefulWidget {
  const _Party(this.sign, this.color, this.done);
  final String sign;
  final Color color;
  final VoidCallback done;
  @override
  State<_Party> createState() => _PartyState();
}

class _PartyState extends State<_Party> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900));
  late final _bits = _Bit.some(54);

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(widget.done);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: Stack(fit: StackFit.expand, children: [
          CustomPaint(painter: _Confetti(_c, _bits)),
          Align(
            alignment: const Alignment(0, -.25),
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, child) {
                final t = _c.value, down = Curves.elasticOut.transform((t / .42).clamp(0, 1)), up = Curves.easeInCubic.transform(((t - .74) / .26).clamp(0, 1));
                return Opacity(
                  opacity: ((t / .06).clamp(0, 1) * (1 - up)).toDouble(),
                  child: Transform.translate(
                    offset: Offset(0, -140 * up),
                    child: Transform.rotate(angle: -.09 + .3 * (1 - down), child: Transform.scale(scale: 1.7 - .7 * down, child: child)),
                  ),
                );
              },
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 28),
                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: PRadius.all(20),
                  border: Border.all(color: Colors.white, width: 5),
                  boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 24, offset: Offset(0, 10))],
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: DefaultTextStyle(
                    style: TextStyle(fontFamily: rowdies, fontWeight: FontWeight.w700, fontSize: 38, height: 1.1, color: PColors.ink),
                    child: Text(widget.sign, maxLines: 1),
                  ),
                ),
              ),
            ),
          ),
        ]),
      );
}

class _Bit {
  const _Bit(this.way, this.speed, this.spin, this.size, this.colour, this.round);
  final double way, speed, spin, size;
  final Color colour;
  final bool round;

  static const _colours = [Color(0xFFFFC53D), Color(0xFF55C184), Color(0xFFFF8A70), Color(0xFFA18DFF), Color(0xFF6FB9EA), Color(0xFFC3CF3F)];

  static List<_Bit> some(int n) {
    final r = Random();
    return [
      for (var i = 0; i < n; i++)
        _Bit(-pi / 2 + (r.nextDouble() - .5) * 2.4, .55 + r.nextDouble() * .75, (r.nextDouble() - .5) * 22, 6 + r.nextDouble() * 7, _colours[i % _colours.length], i % 4 == 0),
    ];
  }
}

class _Confetti extends CustomPainter {
  _Confetti(this.t, this.bits) : super(repaint: t);
  final Animation<double> t;
  final List<_Bit> bits;

  @override
  void paint(Canvas canvas, Size size) {
    final s = t.value * 1.9, from = Offset(size.width / 2, size.height * .42), throwing = min(size.height, 900) * .95;
    final paint = Paint();
    for (final b in bits) {
      // Thrown up, slowed by the air, then falling
      final out = (1 - exp(-2.6 * s)) / 2.6 * throwing * b.speed * 1.5;
      final at = from + Offset(cos(b.way) * out, sin(b.way) * out + size.height * .32 * s * s);
      if (at.dy > size.height + 20) continue;
      paint.color = b.colour.withValues(alpha: (1 - (t.value - .75) / .25).clamp(0, 1).toDouble());
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(b.spin * s * .4);
      canvas.scale(1, cos(b.spin * s * .7).abs() * .8 + .2); // it turns over as it falls
      b.round ? canvas.drawCircle(Offset.zero, b.size / 2, paint) : canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: b.size, height: b.size * .55), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Confetti old) => false;
}
