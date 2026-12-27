import 'dart:math';
import 'package:flutter/widgets.dart';
import 'motion.dart';

/// Little painted scenes for the parts of Plaza. Each one rests as a plain picture and acts out its part when it's played.
/// The same resting pictures are drawn in web/index.html, for the page that shows before the app does.
enum Art { lodge, market, mates, party, book, pot, scissors, map }

class KindArt extends StatefulWidget {
  const KindArt(this.art, {super.key, required this.deep, this.size = 44});
  final Art art;
  final Color deep;
  final double size;
  @override
  State<KindArt> createState() => KindArtState();
}

class KindArtState extends State<KindArt> with SingleTickerProviderStateMixin, PlaysOnce {
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(widget.size), painter: _Scene(widget.art, widget.deep, reel));
}

const _light = Color(0xFFFFFFFF), _lamp = Color(0xFFFFE9A8);

class _Scene extends CustomPainter {
  _Scene(this.art, this.deep, this.time) : super(repaint: time);
  final Art art;
  final Color deep;
  final Animation<double> time;

  /// Up and down again between [a] and [b].
  static double _bump(double t, double a, double b) => t <= a || t >= b ? 0 : sin((t - a) / (b - a) * pi);

  /// From 0 to 1 between [a] and [b].
  static double _go(double t, double a, double b, [Curve c = Curves.easeOut]) => c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48);
    final t = time.value, d = Paint()..color = deep, l = Paint()..color = _light;
    switch (art) {
      case Art.lodge:
        _lodge(canvas, t, d, l);
      case Art.market:
        _market(canvas, t, d, l);
      case Art.mates:
        _mates(canvas, t, d, l);
      case Art.party:
        _party(canvas, t, d, l);
      case Art.book:
        _book(canvas, t, d, l);
      case Art.pot:
        _pot(canvas, t, d, l);
      case Art.scissors:
        _scissors(canvas, t, d, l);
      case Art.map:
        _map(canvas, t, d, l);
    }
  }

  static RRect _box(double x, double y, double w, double h, [double r = 1.5]) => RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));

  Paint _line(Paint p, double w) => Paint()
    ..color = p.color
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  /// The lights go out, come on one after the other, and somebody opens the door.
  void _lodge(Canvas c, double t, Paint d, Paint l) {
    c.drawRRect(_box(10, 20, 28, 21, 2), d);
    c.save();
    c.translate(0, -3.5 * _bump(t, 0, .22));
    c.drawPath(Path()..addPolygon(const [Offset(6, 21), Offset(24, 8), Offset(42, 21)], true), d);
    c.drawPath(Path()..addPolygon(const [Offset(6, 21), Offset(24, 8), Offset(42, 21)], true), _line(d, 3));
    c.restore();
    for (final (i, x) in const [13.5, 29.5].indexed) {
      final dark = t > .08 && t < .3 + .22 * i;
      c.drawRRect(_box(x, 25, 5, 5.5, 1), dark ? (Paint()..color = _light.withValues(alpha: .25)) : (Paint()..color = _lamp));
    }
    c.drawRRect(_box(21, 29, 6, 12, 1), Paint()..color = _lamp);
    final open = _bump(t, .5, 1);
    c.drawPath(Path()..addPolygon([const Offset(21, 29), Offset(27 - 4.6 * open, 29 + 1.4 * open), Offset(27 - 4.6 * open, 41 + 1.2 * open), const Offset(21, 41)], true), l);
  }

  /// Wind runs through the awning.
  void _market(Canvas c, double t, Paint d, Paint l) {
    c.drawRRect(_box(9, 21, 30, 20, 2), d);
    c.drawRRect(_box(13, 28, 13, 8, 1), Paint()..color = _lamp);
    c.drawRRect(_box(29, 28, 6, 13, 1), l);
    const top = 8.0, low = 19.0;
    for (var i = 0; i < 5; i++) {
      final air = sin(t * 3 * 2 * pi - i * .9) * sin(t * pi) * 2.2;
      double x(int n, double at) => 24 + (n - 2.5) * (at == top ? 6.6 : 8);
      final y = low + air;
      c.drawPath(
        Path()
          ..moveTo(x(i, top), top)
          ..lineTo(x(i + 1, top), top)
          ..lineTo(x(i + 1, low), y)
          ..arcToPoint(Offset(x(i, low), y), radius: const Radius.circular(4))
          ..close(),
        i.isEven ? d : l,
      );
    }
    c.drawRRect(_box(7, 6, 34, 3.4, 1.7), d);
  }

  /// Two people nod to each other and get a key.
  void _mates(Canvas c, double t, Paint d, Paint l) {
    final lean = _bump(t, 0, .9);
    void one(double x, double side, Paint p) {
      c.save();
      c.translate(x, 41);
      c.rotate(side * .07 * lean);
      c.translate(0, -2.4 * _bump(t, side > 0 ? 0 : .12, side > 0 ? .25 : .37) - 2.4 * _bump(t, .5, .75));
      c.drawPath(
        Path()
          ..moveTo(-9.5, 0)
          ..lineTo(-9.5, -4)
          ..arcToPoint(const Offset(9.5, -4), radius: const Radius.elliptical(9.5, 9.5))
          ..lineTo(9.5, 0)
          ..close(),
        p,
      );
      c.drawCircle(const Offset(0, -21), 6.4, p);
      c.restore();
    }

    one(33.5, -1, l);
    one(16.5, 1, d);
    // The key to the room they'll share
    final h = _go(t, .22, .45, Curves.easeOutBack), gone = _go(t, .82, 1);
    if (h > 0 && gone < 1) {
      final p = Paint()..color = deep.withValues(alpha: 1 - gone);
      c.save();
      c.translate(25, 7);
      c.rotate(.5 * sin((t - .22) * 7 * pi) * (1 - t));
      c.scale(h);
      c.drawCircle(const Offset(-5, 0), 3.4, _line(p, 2.6));
      c.drawLine(const Offset(-1.4, 0), const Offset(8, 0), _line(p, 2.6));
      c.drawLine(const Offset(4, 0), const Offset(4, 3.4), _line(p, 2.4));
      c.drawLine(const Offset(8, 0), const Offset(8, 3.4), _line(p, 2.4));
      c.restore();
    }
  }

  /// The popper goes off.
  void _party(Canvas c, double t, Paint d, Paint l) {
    const bits = [(20.0, 9.0), (28.0, 14.0), (35.0, 8.0), (38.0, 18.0), (31.0, 22.0), (40.0, 28.0), (27.0, 5.0)];
    final out = t == 0 ? 1.0 : _go(t, .18, .8, Curves.easeOutBack);
    for (final (i, (x, y)) in bits.indexed) {
      if (out <= 0) break;
      c.save();
      c.translate(20 + (x - 20) * out, 28 + (y - 28) * out);
      c.rotate(i * .9 + (1 - out) * 7);
      i.isEven ? c.drawRRect(_box(-2.4, -1.6, 4.8, 3.2, 1), i % 4 == 0 ? l : d) : c.drawCircle(Offset.zero, 2.1, i == 3 ? d : l);
      c.restore();
    }
    c.save();
    c.translate(-3 * _bump(t, .12, .4), 3 * _bump(t, .12, .4));
    c.drawPath(Path()..addPolygon(const [Offset(8, 41), Offset(15, 21), Offset(28, 34)], true), d);
    c.drawPath(Path()..addPolygon(const [Offset(8, 41), Offset(15, 21), Offset(28, 34)], true), _line(d, 3));
    c.drawLine(const Offset(12.4, 32.5), const Offset(16.6, 36.7), _line(l, 2.4));
    c.restore();
  }

  /// A page turns.
  void _book(Canvas c, double t, Paint d, Paint l) {
    c.drawRRect(_box(5, 12, 38, 28, 3), d);
    void page(double k, Paint p) => c.drawPath(
          Path()
            ..moveTo(24, 14)
            ..quadraticBezierTo(24 + 8 * k, 10 - 5 * (1 - k.abs()), 24 + 16 * k, 13 - 6 * (1 - k.abs()))
            ..lineTo(24 + 16 * k, 36 - 6 * (1 - k.abs()))
            ..quadraticBezierTo(24 + 8 * k, 33 - 5 * (1 - k.abs()), 24, 37)
            ..close(),
          p,
        );
    page(-1, l);
    page(1, l);
    for (var i = 0; i < 3; i++) {
      c.drawLine(Offset(12, 19.0 + 5 * i), Offset(20, 19.6 + 5 * i), _line(d, 1.6));
      c.drawLine(Offset(28, 19.6 + 5 * i), Offset(36, 19.0 + 5 * i), _line(d, 1.6));
    }
    if (t > 0) page(cos(pi * _go(t, .05, .7, Curves.easeInOut)), Paint()..color = _lamp.withValues(alpha: 1 - _go(t, .75, 1)));
    c.drawLine(const Offset(24, 14), const Offset(24, 37), _line(d, 1.4));
  }

  /// Hot: the steam curls up.
  void _pot(Canvas c, double t, Paint d, Paint l) {
    for (var i = 0; i < 3; i++) {
      final path = Path(), x = 16.0 + 8 * i;
      for (var k = 0; k <= 8; k++) {
        final p = Offset(x + 2 * sin(k * .8 + i - t * 4 * pi), 17 - k * 1.5 - 2 * _bump(t, 0, 1));
        k == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      c.drawPath(path, _line(l, 2.4));
    }
    c.save();
    c.translate(24, 40);
    c.rotate(.09 * sin(t * 4 * pi) * (1 - t));
    c.translate(-24, -40);
    c.drawPath(Path()..addOval(const Rect.fromLTWH(11, 19, 26, 11)), Paint()..color = _lamp);
    c.drawPath(
      Path()
        ..moveTo(7, 25)
        ..lineTo(41, 25)
        ..cubicTo(41, 34, 35, 39, 30, 40)
        ..lineTo(18, 40)
        ..cubicTo(13, 39, 7, 34, 7, 25)
        ..close(),
      d,
    );
    c.drawRRect(_box(16, 39, 16, 3, 1.5), d);
    c.restore();
  }

  /// Snip, snip.
  void _scissors(Canvas c, double t, Paint d, Paint l) {
    final open = .42 * (.12 + .88 * cos(t * 2 * pi).abs());
    c.save();
    c.translate(24, 25);
    for (final (s, p) in [(-1.0, l), (1.0, d)]) {
      c.save();
      c.rotate(s * open);
      c.drawPath(Path()..addPolygon(const [Offset(-2.2, 4), Offset(-1, -19), Offset(2.4, -14), Offset(2.2, 4)], true), p);
      c.drawCircle(Offset(s * -1, 11.5), 5, _line(p, 3.4));
      c.restore();
    }
    c.drawCircle(Offset.zero, 1.6, Paint()..color = _lamp);
    c.restore();
  }

  /// The pin jumps and lands.
  void _map(Canvas c, double t, Paint d, Paint l) {
    final fold = 1.6 * _bump(t, .45, .85);
    for (var i = 0; i < 3; i++) {
      final x = 7.0 + i * 11.4, a = (i.isEven ? 0.0 : 4.0), b = (i.isEven ? 4.0 : 0.0);
      c.drawPath(
        Path()..addPolygon([Offset(x, 16 + a - (i.isEven ? 0 : fold)), Offset(x + 11.4, 16 + b - (i.isEven ? fold : 0)), Offset(x + 11.4, 37 + b), Offset(x, 37 + a)], true),
        i == 1 ? (Paint()..color = _lamp) : l,
      );
    }
    final ring = _go(t, .5, .95);
    if (ring > 0 && ring < 1) {
      c.drawOval(Rect.fromCenter(center: const Offset(24, 31), width: 24 * ring, height: 10 * ring), _line(Paint()..color = deep.withValues(alpha: 1 - ring), 1.8));
    }
    c.save();
    c.translate(0, -7 * _bump(t, 0, .5) - 2.5 * _bump(t, .5, .75));
    c.drawPath(
      Path()
        ..moveTo(24, 31)
        ..cubicTo(17, 23, 14.5, 19.5, 14.5, 15.5)
        ..arcToPoint(const Offset(33.5, 15.5), radius: const Radius.circular(9.5))
        ..cubicTo(33.5, 19.5, 31, 23, 24, 31)
        ..close(),
      d,
    );
    c.drawCircle(const Offset(24, 15.5), 3.6, l);
    c.restore();
  }

  @override
  bool shouldRepaint(_Scene old) => old.art != art || old.deep != deep || old.time != time;
}
