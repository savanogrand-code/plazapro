import 'dart:math';
import 'dart:ui' show lerpDouble;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../theme/theme.dart';
import 'motion.dart';
import 'plaza_line.dart';

/// Pull down and the Plaza P is drawn as far as you've pulled. It keeps drawing itself until the page is fresh.
class PlazaRefresh extends StatefulWidget {
  const PlazaRefresh({super.key, required this.onRefresh, required this.child});
  final RefreshCallback onRefresh;
  final Widget child;
  @override
  State<PlazaRefresh> createState() => _PlazaRefreshState();
}

class _PlazaRefreshState extends State<PlazaRefresh> with SingleTickerProviderStateMixin {
  late final _drop = AnimationController(vsync: this, duration: const Duration(milliseconds: 260)); // 0 away, 1 down
  final _drawn = ValueNotifier<double>(0);
  double _pulled = 0;
  RefreshIndicatorStatus? _status;

  bool _look(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollStartNotification) _pulled = 0;
    if (n is OverscrollNotification) _pulled -= n.overscroll;
    if (n is ScrollUpdateNotification && n.dragDetails != null) _pulled -= n.scrollDelta ?? 0;
    if (_status == RefreshIndicatorStatus.drag || _status == RefreshIndicatorStatus.armed) {
      // A sixth of the page is where letting go refreshes it, so there the P is whole
      final part = (_pulled / (n.metrics.viewportDimension / 6)).clamp(0.0, 1.0);
      _drawn.value = part;
      _drop.value = min(1, part * 1.6);
    }
    return false;
  }

  void _change(RefreshIndicatorStatus? s) {
    if (!mounted) return;
    if (s == RefreshIndicatorStatus.armed && _status != s) HapticFeedback.selectionClick().ignore();
    setState(() => _status = s);
    switch (s) {
      case RefreshIndicatorStatus.snap || RefreshIndicatorStatus.refresh:
        _drop.forward();
      case RefreshIndicatorStatus.done || RefreshIndicatorStatus.canceled || null:
        _drop.reverse();
      case RefreshIndicatorStatus.drag || RefreshIndicatorStatus.armed:
        break;
    }
  }

  @override
  void dispose() {
    _drop.dispose();
    _drawn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final busy = _status == RefreshIndicatorStatus.snap || _status == RefreshIndicatorStatus.refresh;
    return Stack(children: [
      NotificationListener<ScrollNotification>(
        onNotification: _look,
        child: RefreshIndicator.noSpinner(onRefresh: widget.onRefresh, onStatusChange: _change, child: widget.child),
      ),
      Positioned(
        top: MediaQuery.paddingOf(context).top,
        left: 0,
        right: 0,
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: _drop,
            builder: (_, child) => _drop.value == 0 ? const SizedBox.shrink() : Transform.translate(offset: Offset(0, -58 + 74 * Curves.easeOut.transform(_drop.value)), child: child),
            child: Center(
              child: Container(
                width: 54,
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: context.colors.primary, shape: BoxShape.circle),
                child: busy ? PlazaLoader(size: 32, color: context.colors.onPrimary) : PulledMark(_drawn, size: 32, color: context.colors.onPrimary),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// The light that passes over a grey shape while its content is on the way.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.radius});
  final double radius;
  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1250));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (still(context)) {
      _c.value = 0;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
          painter: _Shine(_c, context.plaza.sunken, Color.lerp(context.plaza.sunken, context.colors.surface, .75)!, widget.radius),
          child: const SizedBox.expand(),
        ),
      );
}

class _Shine extends CustomPainter {
  _Shine(this.t, this.base, this.light, this.radius) : super(repaint: t);
  final Animation<double> t;
  final Color base, light;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size, x = -1.8 + 3.6 * t.value;
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, Radius.circular(radius)),
      Paint()..shader = LinearGradient(begin: Alignment(x - .8, -.3), end: Alignment(x + .8, .3), colors: [base, light, base]).createShader(box),
    );
  }

  @override
  bool shouldRepaint(_Shine old) => old.base != base || old.light != light || old.radius != radius;
}

/// One gleam across a sticker, a moment after it appears. With [side] it gleams again each time its card comes to the front.
class Gleam extends StatefulWidget {
  const Gleam({super.key, required this.child, required this.radius, this.side, this.wait = 600});
  final Widget child;
  final double radius;
  final ValueNotifier<double>? side;
  final int wait;
  @override
  State<Gleam> createState() => _GleamState();
}

class _GleamState extends State<Gleam> with SingleTickerProviderStateMixin, PlaysOnce {
  bool _front = false;

  void _look() {
    final front = widget.side!.value.abs() < .01;
    if (front && !_front) play();
    _front = front;
  }

  @override
  void initState() {
    super.initState();
    reel.duration = const Duration(milliseconds: 750);
    widget.side?.addListener(_look);
    Future<void>.delayed(Duration(milliseconds: widget.wait), () {
      if (mounted && canShowOff(context)) play();
    });
  }

  @override
  void didUpdateWidget(Gleam old) {
    super.didUpdateWidget(old);
    if (old.side == widget.side) return;
    old.side?.removeListener(_look);
    widget.side?.addListener(_look);
  }

  @override
  void dispose() {
    widget.side?.removeListener(_look);
    super.dispose();
  }

  @override
  // A layer of its own, so the photo behind a sticker isn't drawn again with it
  Widget build(BuildContext context) => RepaintBoundary(child: CustomPaint(foregroundPainter: _Sweep(reel, widget.radius), child: widget.child));
}

class _Sweep extends CustomPainter {
  _Sweep(this.t, this.radius) : super(repaint: t);
  final Animation<double> t;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (t.value == 0 || t.value == 1) return;
    final wide = max(18.0, size.width * .26), x = lerpDouble(-wide * 2, size.width + wide, Curves.easeInOut.transform(t.value))!;
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)));
    canvas.drawPath(
      Path()
        ..moveTo(x + wide * .6, 0)
        ..lineTo(x + wide * 1.6, 0)
        ..lineTo(x + wide, size.height)
        ..lineTo(x, size.height)
        ..close(),
      // Soft at both edges, like light on lacquer
      Paint()
        ..shader = LinearGradient(colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: .75), Colors.white.withValues(alpha: 0)])
            .createShader(Rect.fromLTWH(x, 0, wide * 1.6, size.height)),
    );
  }

  @override
  bool shouldRepaint(_Sweep old) => old.t != t || old.radius != radius;
}

/// A number that counts up to where it is. Screen readers hear only where it ends.
class CountUp extends StatelessWidget {
  const CountUp(this.value, {super.key, this.style});
  final int value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: still(context) ? value.toDouble() : 0, end: value.toDouble()),
        duration: motion(context, 650),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) => Text('${v.round()}', semanticsLabel: '$value', style: style),
      );
}

/// A photo at the top of a page: goes up slower than the words, and grows when the page is pulled down.
class Drift extends StatelessWidget {
  const Drift({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final at = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
    if (at == null || still(context)) return child;
    return ClipRect(
      clipper: const _OpenTop(),
      child: AnimatedBuilder(
        animation: at,
        builder: (_, child) {
          final y = at.hasPixels ? at.pixels : 0.0;
          return y >= 0
              ? Transform.translate(offset: Offset(0, y * .35), child: child)
              : Transform.scale(scale: 1 - y / 400, alignment: Alignment.bottomCenter, child: child);
        },
        child: RepaintBoundary(child: child),
      ),
    );
  }
}

/// Cuts only at the bottom, where the words begin.
class _OpenTop extends CustomClipper<Rect> {
  const _OpenTop();
  @override
  Rect getClip(Size size) => Rect.fromLTRB(-size.width, -size.height, size.width * 2, size.height);
  @override
  bool shouldReclip(_OpenTop old) => false;
}

/// The mark over the open tab. It stretches on its way to the next one, like a drop of paint.
class TabMark extends StatefulWidget {
  const TabMark({super.key, required this.index, required this.count});
  final int index, count;
  @override
  State<TabMark> createState() => _TabMarkState();
}

class _TabMarkState extends State<TabMark> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 380), value: 1);
  late int _from = widget.index;

  @override
  void didUpdateWidget(TabMark old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    _from = old.index;
    if (!still(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(child: CustomPaint(size: const Size(double.infinity, 4), painter: _Mark(_c, _from, widget.index, widget.count, context.colors.primary))),
      );
}

class _Mark extends CustomPainter {
  _Mark(this.t, this.from, this.to, this.count, this.color) : super(repaint: t);
  final Animation<double> t;
  final int from, to, count;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const half = 17.0;
    final tab = size.width / count, a = (from + .5) * tab, b = (to + .5) * tab;
    // The side that leads runs ahead, the other one catches up
    final fast = Curves.easeOutCubic.transform(t.value), slow = Curves.easeInOutCubic.transform(t.value), right = to > from;
    final l = lerpDouble(a, b, right ? slow : fast)! - half, r = lerpDouble(a, b, right ? fast : slow)! + half;
    canvas.drawRRect(RRect.fromLTRBAndCorners(l, 0, r, 4, bottomLeft: const Radius.circular(4), bottomRight: const Radius.circular(4)), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Mark old) => old.from != from || old.to != to || old.count != count || old.color != color;
}

/// A card you can hold: it turns over when it's handed to you, and leans to the finger. Let go and it lies flat again.
class HandCard extends StatefulWidget {
  const HandCard({super.key, required this.child});
  final Widget child;
  @override
  State<HandCard> createState() => _HandCardState();
}

class _HandCardState extends State<HandCard> with TickerProviderStateMixin {
  late final _turn = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  late final AnimationController _back = AnimationController(vsync: this, duration: const Duration(milliseconds: 420))
    ..addListener(() => _lean.value = Offset.lerp(_held, Offset.zero, Curves.easeOutBack.transform(_back.value))!);
  final _lean = ValueNotifier<Offset>(Offset.zero);
  Offset _held = Offset.zero;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_turn.value == 0) still(context) ? _turn.value = 1 : _turn.forward();
  }

  void _to(Offset at) {
    final s = context.size;
    if (still(context) || s == null) return;
    _back.stop();
    _lean.value = Offset((at.dx / s.width * 2 - 1).clamp(-1, 1), (at.dy / s.height * 2 - 1).clamp(-1, 1));
  }

  void _leave() {
    if (_lean.value == Offset.zero) return;
    _held = _lean.value;
    _back.forward(from: 0);
  }

  @override
  void dispose() {
    _turn.dispose();
    _back.dispose();
    _lean.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (e) => _to(e.localPosition),
        onPointerMove: (e) => _to(e.localPosition),
        onPointerUp: (_) => _leave(),
        onPointerCancel: (_) => _leave(),
        child: AnimatedBuilder(
          animation: Listenable.merge([_turn, _lean]),
          builder: (_, child) {
            final open = Curves.easeOutBack.transform(_turn.value), lean = _lean.value;
            if (open == 1 && lean == Offset.zero) return child!; // flat, so the code scans
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, .0011)
                ..rotateX(-lean.dy * .13)
                ..rotateY(lean.dx * .17 + (1 - open) * -1.5),
              child: child,
            );
          },
          child: widget.child,
        ),
      );
}

/// What a button says dips a little while the button is held.
Widget dip(BuildContext context, Set<WidgetState> states, Widget? child) =>
    AnimatedScale(scale: states.contains(WidgetState.pressed) ? .93 : 1, duration: motion(context, 110), curve: Curves.easeOut, child: child);

/// One small thing turning into another in the same place, like the microphone into the send arrow.
class Morph extends StatelessWidget {
  const Morph({super.key, required this.child});

  /// Needs a key of its own.
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: motion(context, 200),
        switchInCurve: Curves.easeOutBack,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, a) => ScaleTransition(scale: a, child: RotationTransition(turns: Tween(begin: -.2, end: 0.0).animate(a), child: child)),
        child: child,
      );
}
