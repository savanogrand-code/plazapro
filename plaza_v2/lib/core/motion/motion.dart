import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';
import '../theme/tokens.dart';
import '../utils/image_url.dart' show hasPicture;
import '../widgets/ui.dart' show NetImage;

/// How Plaza moves. Three rules keep it quick on small phones: only position, size and opacity change; every move is short
/// and ends by itself (nothing loops while a page is just being looked at); nothing ever has to be waited for.
/// People who ask their device for less motion get none.
bool still(BuildContext context) => MediaQuery.disableAnimationsOf(context);

Duration motion(BuildContext context, [int ms = 220]) => still(context) ? Duration.zero : Duration(milliseconds: ms);

/// On the web a ready page is on the screen before the app is. The app takes its place without a flicker, so nothing makes
/// an entrance until a moment later.
abstract final class Entrances {
  static bool open = !kIsWeb;
  static final _made = <Object>{};
  static void openSoon() => Timer(const Duration(seconds: 4), () => open = true);
}

/// A fade that takes itself off when [run] is over. A finished one would still cost a layer in every frame of scrolling.
class _Fade extends StatefulWidget {
  const _Fade(this.run, this.light, {required this.child});
  final AnimationController run;
  final Animation<double> light;
  final Widget child;
  @override
  State<_Fade> createState() => _FadeState();
}

class _FadeState extends State<_Fade> {
  final _child = GlobalKey(); // what's inside stays as it is
  late bool _on = !widget.run.isCompleted;

  void _look(AnimationStatus s) {
    final on = !s.isCompleted;
    if (on != _on && mounted) setState(() => _on = on);
  }

  @override
  void initState() {
    super.initState();
    widget.run.addStatusListener(_look);
  }

  @override
  void dispose() {
    widget.run.removeStatusListener(_look);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = KeyedSubtree(key: _child, child: widget.child);
    return _on ? FadeTransition(opacity: widget.light, child: child) : child;
  }
}

/// Comes up into its place, a little after the one before it. Once per [id], so scrolling back stays calm.
class Enter extends StatefulWidget {
  const Enter({super.key, required this.child, this.index = 0, this.id, this.rise = 18, this.fade = true});
  final Widget child;
  final int index;
  final Object? id;
  final double rise;

  /// Off on a page that fades in by itself: a layer for each part would only make opening it slower.
  final bool fade;
  @override
  State<Enter> createState() => _EnterState();
}

class _EnterState extends State<Enter> with SingleTickerProviderStateMixin {
  AnimationController? _c;
  Animation<double>? _in;
  bool _began = false, _light = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_began) return;
    _began = true;
    final id = widget.id;
    if (!Entrances.open || still(context) || (id != null && !Entrances._made.add(id))) return;
    // What scrolls into sight only slides the last bit: no fade, so no layer. In a fast scroll it's simply there
    _light = _scrolling(context);
    if (_light && (id == null || Scrollable.recommendDeferredLoadingForContext(context))) return;
    final wait = _light ? 0 : 40 * min<int>(widget.index, 6), c = _c = AnimationController(vsync: this, duration: Duration(milliseconds: 340 + wait));
    _in = CurvedAnimation(parent: c, curve: Interval(wait / (340 + wait), 1, curve: Curves.easeOutCubic));
    c.forward();
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final move = _in;
    if (move == null) return widget.child;
    final moved = AnimatedBuilder(
      animation: move,
      builder: (_, child) => Transform.translate(offset: Offset(0, (_light ? 34 : widget.rise) * (1 - move.value)), child: child),
      child: widget.child,
    );
    return _light || !widget.fade ? moved : _Fade(_c!, move, child: moved);
  }
}

bool _scrolling(BuildContext context) => Scrollable.maybeOf(context, axis: Axis.vertical)?.position.isScrollingNotifier.value ?? false;

/// Whether something may move by itself now: its tab is open, it's in sight, and the page isn't being scrolled.
bool canShowOff(BuildContext context) {
  if (still(context) || !TickerMode.valuesOf(context).enabled) return false;
  if (_scrolling(context)) return false;
  final box = context.findRenderObject() as RenderBox?;
  return box != null && box.attached && box.localToGlobal(Offset.zero).dy > -box.size.height / 2;
}

/// Gives a little under the finger and springs back.
class Press extends StatefulWidget {
  const Press({super.key, required this.child, this.depth = .035, this.onDown});
  final Widget child;
  final double depth;
  final VoidCallback? onDown;

  static int? _taken;

  /// For a button on top of a card: the card stays put when only the button is touched.
  static void keep(PointerDownEvent e) => _taken = e.pointer;

  @override
  State<Press> createState() => PressState();
}

class PressState extends State<Press> with SingleTickerProviderStateMixin {
  late final _c = AnimationController.unbounded(vsync: this);
  Offset? _from;

  void _to(double x) {
    if (still(context)) return;
    _c.animateWith(SpringSimulation(const SpringDescription(mass: 1, stiffness: 620, damping: 24), _c.value, x, _c.velocity));
  }

  void _down(PointerDownEvent e) {
    if (Press._taken == e.pointer) return;
    _from = e.position;
    FlyFrom._tapped.value = this;
    widget.onDown?.call();
    _to(1);
  }

  void _up() {
    if (_from == null) return;
    _from = null;
    _to(0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: _down,
        onPointerMove: (e) {
          if (_from != null && (e.position - _from!).distance > 10) _up(); // they are scrolling
        },
        onPointerUp: (_) => _up(),
        onPointerCancel: (_) => _up(),
        child: AnimatedBuilder(animation: _c, builder: (_, child) => Transform.scale(scale: 1 - widget.depth * _c.value, child: child), child: widget.child),
      );
}

/// Pops when [value] changes. With [first] it also pops when it appears.
class Pop extends StatefulWidget {
  const Pop({super.key, required this.child, this.value, this.first = false, this.from = .6});
  final Widget child;
  final Object? value;
  final bool first;
  final double from;
  @override
  State<Pop> createState() => _PopState();
}

class _PopState extends State<Pop> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520), value: 1);
  late final _size = Tween(begin: widget.from, end: 1.0).animate(CurvedAnimation(parent: _c, curve: const ElasticOutCurve(.55)));
  bool _began = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_began) return;
    _began = true;
    if (widget.first && Entrances.open && !still(context)) _c.forward(from: 0);
  }

  @override
  void didUpdateWidget(Pop old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value && !still(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(scale: _size, child: widget.child);
}

/// A sign on its nail: swings when it's hung up, and settles.
class Swing extends StatefulWidget {
  const Swing({super.key, required this.child, this.index = 0, this.degrees = 7});
  final Widget child;
  final int index;
  final double degrees;
  @override
  State<Swing> createState() => _SwingState();
}

class _SwingState extends State<Swing> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: Duration(milliseconds: 1100 + 60 * widget.index));
  bool _began = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_began) return;
    _began = true;
    still(context) ? _c.value = 1 : _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          final t = _c.value, turn = widget.degrees * pi / 180 * (widget.index.isOdd ? -1 : 1);
          return Transform.rotate(angle: turn * pow(1 - t, 2) * cos(t * 5 * pi), alignment: Alignment.topCenter, child: child);
        },
        child: widget.child,
      );
}

/// A tab's page, as it comes to the front.
class TabTurn extends StatefulWidget {
  const TabTurn({super.key, required this.index, required this.child});
  final int index;
  final Widget child;
  @override
  State<TabTurn> createState() => _TabTurnState();
}

class _TabTurnState extends State<TabTurn> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 240), value: 1);
  late final _in = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  late final _light = Tween(begin: .25, end: 1.0).animate(_in);
  double _side = 1;

  @override
  void didUpdateWidget(TabTurn old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    Entrances.open = true;
    _side = widget.index > old.index ? 1 : -1;
    if (!still(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _in.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _light,
        child: AnimatedBuilder(animation: _in, builder: (_, child) => Transform.translate(offset: Offset(22 * _side * (1 - _in.value), 0), child: child), child: widget.child),
      );
}

/// The photo on a card that flies open into the photo on its page. Goes inside a [Press].
/// The same post can stand on a page twice, so only the card that was touched takes part.
class FlyFrom extends StatefulWidget {
  const FlyFrom({super.key, required this.id, required this.url, required this.radius, required this.child});
  final String id;
  final String? url;
  final double radius;
  final Widget child;

  static final _tapped = ValueNotifier<PressState?>(null);

  @override
  State<FlyFrom> createState() => _FlyFromState();
}

class _FlyFromState extends State<FlyFrom> {
  late final PressState? _card = context.findAncestorStateOfType<PressState>();
  bool _mine = false;

  void _look() {
    final mine = _card != null && FlyFrom._tapped.value == _card;
    if (mine != _mine) setState(() => _mine = mine);
  }

  @override
  void initState() {
    super.initState();
    FlyFrom._tapped.addListener(_look);
  }

  @override
  void dispose() {
    FlyFrom._tapped.removeListener(_look);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => hasPicture(widget.url) && !still(context)
      ? Hero(tag: _mine ? 'photo:${widget.id}' : this, flightShuttleBuilder: _flight(widget.url!, widget.radius), child: widget.child)
      : widget.child;
}

/// Where it lands.
class FlyTo extends StatelessWidget {
  const FlyTo({super.key, required this.id, required this.url, required this.child, this.enabled = true});
  final String id;
  final String? url;
  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context) => hasPicture(url) && !still(context)
      ? HeroMode(enabled: enabled, child: Hero(tag: 'photo:$id', flightShuttleBuilder: _flight(url!, PRadius.md), child: child))
      : child;
}

/// In the air it's the copy that is on the device already, so nothing is fetched on the way.
HeroFlightShuttleBuilder _flight(String url, double radius) => (_, way, _, _, _) => AnimatedBuilder(
      animation: way,
      builder: (_, child) => ClipRRect(borderRadius: PRadius.all(radius * (1 - way.value)), child: child),
      child: NetImage(url, still: true),
    );

/// A new message lands in the chat from its own side.
class Arrive extends StatefulWidget {
  const Arrive({super.key, required this.mine, required this.child, this.on = true});
  final bool mine, on;
  final Widget child;
  @override
  State<Arrive> createState() => _ArriveState();
}

class _ArriveState extends State<Arrive> with SingleTickerProviderStateMixin {
  AnimationController? _c;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c == null && widget.on && !still(context)) _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 380))..forward();
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) return widget.child;
    return _Fade(
      c,
      CurvedAnimation(parent: c, curve: const Interval(0, .5)),
      child: ScaleTransition(
        scale: Tween(begin: .7, end: 1.0).animate(CurvedAnimation(parent: c, curve: Curves.easeOutBack)),
        alignment: widget.mine ? Alignment.bottomRight : Alignment.bottomLeft,
        child: widget.child,
      ),
    );
  }
}

/// Words that roll over like a departure board: [words] once round, then back to the first.
class RollingWords extends StatefulWidget {
  const RollingWords(this.words, {super.key, this.style});
  final List<String> words;
  final TextStyle? style;
  @override
  State<RollingWords> createState() => _RollingWordsState();
}

class _RollingWordsState extends State<RollingWords> {
  int _at = 0;
  Timer? _next;

  @override
  void initState() {
    super.initState();
    _next = Timer.periodic(const Duration(milliseconds: 3200), (t) {
      if (!mounted || !canShowOff(context)) return;
      setState(() => _at = (_at + 1) % widget.words.length);
      if (_at == 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRect(
        child: AnimatedSwitcher(
          duration: motion(context, 380),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder: (now, before) => Stack(alignment: Alignment.centerLeft, children: [...before, ?now]),
          transitionBuilder: (child, a) => SlideTransition(
            position: Tween(begin: Offset(0, child.key == ValueKey(_at) ? 1 : -1), end: Offset.zero).animate(a),
            child: FadeTransition(opacity: a, child: child),
          ),
          child: Text(widget.words[_at], key: ValueKey(_at), maxLines: 1, overflow: TextOverflow.ellipsis, style: widget.style),
        ),
      );
}

/// A heart that bursts when [on] turns true by a tap.
class HeartPop extends StatefulWidget {
  const HeartPop({super.key, required this.child, required this.on, required this.tapped});
  final Widget child;
  final bool on, tapped;
  @override
  State<HeartPop> createState() => _HeartPopState();
}

class _HeartPopState extends State<HeartPop> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 620), value: 1);

  @override
  void didUpdateWidget(HeartPop old) {
    super.didUpdateWidget(old);
    if (widget.on && !old.on && widget.tapped && !still(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _Burst(_c),
        child: ScaleTransition(scale: Tween(begin: .3, end: 1.0).animate(CurvedAnimation(parent: _c, curve: const ElasticOutCurve(.5))), child: widget.child),
      );
}

class _Burst extends CustomPainter {
  _Burst(this.t) : super(repaint: t);
  final Animation<double> t;
  static const _colours = [Color(0xFFFFC53D), Color(0xFFFF7A5C), Color(0xFF55C184), Color(0xFF6FB9EA)];

  @override
  void paint(Canvas canvas, Size size) {
    if (t.value >= 1) return;
    final c = size.center(Offset.zero), out = Curves.easeOutCubic.transform(t.value), left = 1 - t.value;
    for (var i = 0; i < 8; i++) {
      canvas.drawCircle(c + Offset.fromDirection(i * pi / 4 + .3, 10 + 16 * out), 2.8 * left, Paint()..color = _colours[i % 4]);
    }
  }

  @override
  bool shouldRepaint(_Burst old) => old.t != t;
}

/// Drives a [CustomPainter] once each time [play] is called. Rests at 0.
mixin PlaysOnce<T extends StatefulWidget> on State<T>, SingleTickerProviderStateMixin<T> {
  late final reel = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  void play() {
    if (!mounted || still(context) || reel.isAnimating || (_muted ?? false)) return;
    reel.forward(from: 0).whenCompleteOrCancel(() {
      if (mounted) reel.value = 0;
    });
  }

  bool? get _muted => !TickerMode.valuesOf(context).enabled;

  @override
  void dispose() {
    reel.dispose();
    super.dispose();
  }
}
