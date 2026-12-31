import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import '../theme/tokens.dart';
import 'motion.dart';

/// The line the Plaza "P" is made of, on the 256 grid of the logo file.
final _strokes = [
  Path()
    ..moveTo(104, 172)
    ..lineTo(138, 172)
    ..arcToPoint(const Offset(138, 11), radius: const Radius.circular(80.5), clockwise: false)
    ..lineTo(46, 11)
    ..lineTo(85, 51.5)
    ..lineTo(138, 51.5)
    ..arcToPoint(const Offset(138, 131.5), radius: const Radius.circular(40))
    ..lineTo(100, 131.5)
    ..arcToPoint(const Offset(78, 153.5), radius: const Radius.circular(22), clockwise: false)
    ..lineTo(78, 249),
  Path()
    ..moveTo(81, 103)
    ..lineTo(38.5, 60.5)
    ..lineTo(38.5, 249),
];
final _lines = [for (final p in _strokes) p.computeMetrics().single];

/// Waiting: the logo draws itself. Only on pages with nothing else to show yet.
class PlazaLoader extends StatefulWidget {
  const PlazaLoader({super.key, this.size = 46, this.color = PColors.gold});
  final double size;
  final Color color;
  @override
  State<PlazaLoader> createState() => _PlazaLoaderState();
}

class _PlazaLoaderState extends State<PlazaLoader> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A phone that asks for less motion still shows that something is happening, slowly
    if (!_c.isAnimating) _c.repeat(period: Duration(milliseconds: still(context) ? 6000 : 1500));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
        child: Semantics(label: 'Loading', child: RepaintBoundary(child: CustomPaint(size: Size.square(widget.size), painter: _Line(_c, widget.color)))),
      );
}

class _Line extends CustomPainter {
  _Line(this.t, this.color) : super(repaint: t);
  final Animation<double> t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 256);
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final head = Curves.easeInOut.transform((t.value / .6).clamp(0, 1)), tail = Curves.easeInOut.transform(((t.value - .45) / .55).clamp(0, 1));
    for (final m in _lines) {
      canvas.drawPath(m.extractPath(0, m.length), ink..color = color.withValues(alpha: .18));
      if (head > tail) canvas.drawPath(m.extractPath(m.length * tail, m.length * head), ink..color = color);
    }
  }

  @override
  bool shouldRepaint(_Line old) => old.t != t || old.color != color;
}

/// The same line, drawn as far as a page has been pulled down.
class PulledMark extends StatelessWidget {
  const PulledMark(this.drawn, {super.key, required this.size, required this.color});
  final Color color;
  final ValueNotifier<double> drawn;
  final double size;
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _Pulled(drawn, color));
}

class _Pulled extends CustomPainter {
  _Pulled(this.drawn, this.color) : super(repaint: drawn);
  final Color color;
  final ValueNotifier<double> drawn;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 256);
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    for (final m in _lines) {
      canvas.drawPath(m.extractPath(0, m.length * drawn.value), ink);
    }
  }

  @override
  bool shouldRepaint(_Pulled old) => old.drawn != drawn || old.color != color;
}

/// The real logo, drawn in one stroke when it appears.
class DrawnMark extends StatefulWidget {
  const DrawnMark({super.key, required this.size, required this.child});
  final double size;
  final Widget child;
  @override
  State<DrawnMark> createState() => _DrawnMarkState();
}

class _DrawnMarkState extends State<DrawnMark> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  bool _began = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_began) return;
    _began = true;
    Entrances.open && !still(context) ? _c.forward() : _c.value = 1;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) => _c.isCompleted ? child! : ClipPath(clipper: _Reveal(_c.value), child: child),
        child: SizedBox.square(dimension: widget.size, child: widget.child),
      );
}

/// A fat line along the logo's own line, as far as it has been drawn.
class _Reveal extends CustomClipper<Path> {
  _Reveal(this.t);
  final double t;

  @override
  Path getClip(Size size) {
    final done = Curves.easeInOutCubic.transform(t), out = Path();
    for (final m in _lines) {
      for (var at = 0.0; at < m.length * done; at += 5) {
        out.addOval(Rect.fromCircle(center: m.getTangentForOffset(at)!.position, radius: 15));
      }
    }
    return out.transform((Matrix4.diagonal3Values(size.width / 256, size.height / 256, 1)).storage);
  }

  @override
  bool shouldReclip(_Reveal old) => old.t != t;
}

/// A tick that is drawn with a pen, on a circle that pops up.
class DrawnTick extends StatefulWidget {
  const DrawnTick({super.key, this.size = 80, required this.color, required this.back});
  final double size;
  final Color color, back;
  @override
  State<DrawnTick> createState() => _DrawnTickState();
}

class _DrawnTickState extends State<DrawnTick> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.value == 0) still(context) ? _c.value = 1 : _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(widget.size), painter: _Tick(_c, widget.color, widget.back));
}

class _Tick extends CustomPainter {
  _Tick(this.t, this.color, this.back) : super(repaint: t);
  final Animation<double> t;
  final Color color, back;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width, disc = Curves.easeOutBack.transform((t.value / .5).clamp(0, 1)), pen = Curves.easeOut.transform(((t.value - .35) / .65).clamp(0, 1));
    canvas.drawCircle(size.center(Offset.zero), s / 2 * disc, Paint()..color = back);
    if (pen == 0) return;
    final ui.PathMetric m = (Path()
          ..moveTo(s * .30, s * .52)
          ..lineTo(s * .44, s * .66)
          ..lineTo(s * .71, s * .37))
        .computeMetrics()
        .single;
    canvas.drawPath(
      m.extractPath(0, m.length * pen),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * .075
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Tick old) => old.t != t || old.color != color;
}
