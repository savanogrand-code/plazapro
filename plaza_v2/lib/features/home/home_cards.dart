import 'dart:async';
import 'dart:math' show min;
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/env.dart';
import '../../core/router/web_links.dart';
import '../../core/tapped.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import '../create/post_style.dart';
import 'home_posts.dart';
import '../../core/motion/kind_art.dart';
import '../../core/motion/motion.dart';

extension KindLook on PostKind {
  IconData get icon => switch (this) {
        PostKind.item => Icons.storefront_rounded,
        PostKind.place => Icons.apartment_rounded,
        PostKind.roommate => Icons.people_rounded,
        PostKind.event => Icons.celebration_rounded,
        PostKind.service => Icons.handyman_rounded,
        PostKind.food => Icons.ramen_dining_rounded,
        PostKind.paper => Icons.menu_book_rounded,
        PostKind.wanted => Icons.campaign_rounded,
        PostKind.moving => Icons.inventory_2_rounded,
        PostKind.drop => Icons.local_fire_department_rounded,
      };
  String get one => switch (this) {
        PostKind.item => 'For sale',
        PostKind.place => 'To let',
        PostKind.roommate => 'Roommate',
        PostKind.event => 'Event',
        PostKind.service => 'Service',
        PostKind.food => 'Food',
        PostKind.paper => 'Past question',
        PostKind.wanted => 'Wanted',
        PostKind.moving => 'Moving out',
        PostKind.drop => 'Friday Drop',
      };
}

/// The web app has no pages for events, services and food, but their public page shows everything.
void openHomePost(BuildContext context, HomePost p) => Env.lite && isAppOnly(p.path)
    ? launchUrl(Uri.parse('${Env.shareUrl}${p.path}'), mode: LaunchMode.externalApplication)
    : openPost(context, p.path, p.id, p.source);

Widget _photo(HomePost p) => p.hasPhoto
    ? NetImage(p.photo, icon: p.kind.icon)
    : ColoredBox(color: Color.alphaBlend(p.kind.pop.withValues(alpha: .45), PColors.paper), child: Center(child: Icon(p.kind.icon, size: 52, color: p.kind.deep)));

/// The big swipeable cards. They move on by themselves, slowly, until someone touches them.
class HomeStage extends StatefulWidget {
  const HomeStage(this.posts, {super.key, required this.onPost});
  final List<HomePost> posts;
  final VoidCallback onPost;
  @override
  State<HomeStage> createState() => _HomeStageState();
}

class _HomeStageState extends State<HomeStage> {
  static const height = 348.0;
  PageController? _pages;
  double _part = 0;
  Timer? _next;
  int _at = 0;
  bool _touched = false;

  int get _count => widget.posts.length + 1;

  void _wait() {
    _next?.cancel();
    if (_touched || MediaQuery.disableAnimationsOf(context) || MediaQuery.accessibleNavigationOf(context)) return;
    _next = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      // Not while another tab is open or the page is scrolled away
      final box = context.findRenderObject() as RenderBox?;
      final seen = TickerMode.valuesOf(context).enabled && box != null && box.attached && box.localToGlobal(Offset.zero).dy > -height / 2;
      if (seen && (_pages?.hasClients ?? false)) {
        _pages!.animateToPage(_at + 1 < _count ? _at + 1 : 0, duration: const Duration(milliseconds: 700), curve: Curves.easeInOutCubic);
      }
      _wait();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _wait();
  }

  @override
  void dispose() {
    _next?.cancel();
    _pages?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final part = min(1.0, min(c.maxWidth * .86, 380) / c.maxWidth);
        if (part != _part) {
          _part = part;
          _pages?.dispose();
          _pages = PageController(viewportFraction: part, initialPage: min(_at, _count - 1));
        }
        return Column(children: [
          SizedBox(
            height: height,
            child: Listener(
              onPointerDown: (_) {
                _touched = true;
                _next?.cancel();
              },
              child: PageView.builder(
                controller: _pages,
                padEnds: false,
                clipBehavior: Clip.none,
                onPageChanged: (i) => setState(() => _at = i),
                itemCount: _count,
                itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: _Moving(_pages!, i, (side) => i < widget.posts.length ? _StageCard(widget.posts[i], side) : _YourCard(widget.onPost)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          ExcludeSemantics(
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < _count; i++)
                AnimatedContainer(
                  duration: motion(context),
                  width: i == _at ? 20 : 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(color: i == _at ? context.colors.onSurface : context.plaza.line, borderRadius: PRadius.all(3)),
                ),
            ]),
          ),
        ]);
      });
}

/// Cards beside the front one stand back a little, and their photos drift as they pass.
class _Moving extends StatefulWidget {
  const _Moving(this.pages, this.i, this.card);
  final PageController pages;
  final int i;

  /// Gets how far the card is from the front: 0 in front, 1 a whole card to the right.
  final Widget Function(ValueNotifier<double> side) card;
  @override
  State<_Moving> createState() => _MovingState();
}

class _MovingState extends State<_Moving> {
  final _side = ValueNotifier<double>(0);

  void _move() {
    if (!mounted || still(context)) return;
    final p = widget.pages;
    _side.value = !p.hasClients || !p.position.hasContentDimensions ? 0.0 : (widget.i - (p.page ?? 0)).clamp(-1.0, 1.0).toDouble();
  }

  @override
  void initState() {
    super.initState();
    widget.pages.addListener(_move);
  }

  @override
  void didUpdateWidget(_Moving old) {
    super.didUpdateWidget(old);
    if (old.pages == widget.pages) return;
    old.pages.removeListener(_move);
    widget.pages.addListener(_move);
  }

  @override
  void dispose() {
    widget.pages.removeListener(_move);
    _side.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: _side,
        builder: (_, side, child) => Transform.scale(scale: 1 - .05 * side.abs(), alignment: side < 0 ? Alignment.centerRight : Alignment.centerLeft, child: child),
        child: widget.card(_side),
      );
}

class _StageCard extends StatelessWidget {
  const _StageCard(this.p, this.side);
  final HomePost p;
  final ValueNotifier<double> side;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: Press(
          child: Material(
          color: p.kind.pop,
          borderRadius: PRadius.all(22),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => openHomePost(context, p),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  child: Stack(fit: StackFit.expand, children: [
                    ClipRRect(
                      borderRadius: PRadius.all(16),
                      child: ValueListenableBuilder(
                        valueListenable: side,
                        builder: (_, side, child) => Transform.translate(offset: Offset(-26 * side, 0), child: Transform.scale(scale: 1 + .18 * side.abs(), child: child)),
                        child: FlyFrom(id: p.id, url: p.photo, radius: 16, child: _photo(p)),
                      ),
                    ),
                    Positioned(left: 10, top: 10, child: p.boosted ? FeaturedSticker(big: true, side: side) : _Label(p.kind.one, p.kind)),
                    if (p.day != null) Positioned(right: 10, top: 10, child: DayBlock(p.day!)),
                  ]),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 12, 14),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      FittedBox(fit: BoxFit.scaleDown, child: Text(p.price, maxLines: 1, style: signFont(26))),
                      const SizedBox(height: 2),
                      Row(children: [
                        Flexible(child: Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleMedium?.copyWith(color: PColors.ink))),
                        if (p.verified) Padding(padding: const EdgeInsets.only(left: 4), child: Icon(Icons.verified_rounded, size: 16, color: p.kind.deep, semanticLabel: 'Verified')),
                      ]),
                      Text(p.about.isEmpty ? p.kind.one : p.about, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(color: PColors.ink)),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  CircleAvatar(radius: 22, backgroundColor: p.kind.deep, child: const Icon(Icons.arrow_forward_rounded, color: Colors.white)),
                ]),
              ),
            ]),
          ),
        ),
        ),
      );
}

/// The last card on the stage: how to get up there.
class _YourCard extends StatelessWidget {
  const _YourCard(this.onPost);
  final VoidCallback onPost;

  @override
  Widget build(BuildContext context) => Material(
        color: PostKind.roommate.pop,
        borderRadius: PRadius.all(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPost,
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.campaign_rounded, size: 56, color: PostKind.roommate.deep),
              const Spacer(),
              Text('This spot can be yours', style: signFont(30)),
              const SizedBox(height: 8),
              Text(
                Env.lite ? 'Post it here, then boost it in the Plaza app. Boosted posts stand here first.' : 'Post it, then boost it. Boosted posts stand here first.',
                style: context.text.bodyLarge?.copyWith(color: PColors.ink, height: 1.35),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                decoration: BoxDecoration(color: PColors.ink, borderRadius: PRadius.all(14)),
                child: Text('Post something', style: context.text.labelLarge?.copyWith(color: Colors.white)),
              ),
            ]),
          ),
        ),
      );
}

class _Label extends StatelessWidget {
  const _Label(this.text, this.kind);
  final String text;
  final PostKind kind;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: PColors.paper, borderRadius: PRadius.all(10)),
        child: Text(text, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: kind.deep)),
      );
}

class DayBlock extends StatelessWidget {
  const DayBlock(this.d, {super.key});
  final DateTime d;
  @override
  Widget build(BuildContext context) => Container(
        width: 50,
        padding: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(color: PColors.paper, borderRadius: PRadius.all(12)),
        child: Column(children: [
          Text(DateFormat('MMM').format(d).toUpperCase(), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: PostKind.event.deep, letterSpacing: .8)),
          Text('${d.day}', style: context.text.headlineSmall?.copyWith(height: 1.1, color: PColors.ink)),
        ]),
      );
}

/// The parts of Plaza as bright tiles, four to a row. They act out their part one after the other when the page opens, and again when touched. Now and then one of them does it alone.
class KindTiles extends StatefulWidget {
  const KindTiles(this.tiles, {super.key});
  final List<({PostKind kind, Art art, String label, String route, bool soon})> tiles;
  @override
  State<KindTiles> createState() => _KindTilesState();
}

class _KindTilesState extends State<KindTiles> {
  final _acts = <Art, GlobalKey<KindArtState>>{};
  final _cues = <Timer>[];
  int _turn = 0;

  GlobalKey<KindArtState> _act(Art a) => _acts.putIfAbsent(a, GlobalKey.new);

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < widget.tiles.length; i++) {
      _cues.add(Timer(Duration(milliseconds: 500 + 140 * i), () => i < widget.tiles.length ? _act(widget.tiles[i].art).currentState?.play() : null));
    }
    _cues.add(Timer.periodic(const Duration(seconds: 7), (t) {
      if (!mounted || widget.tiles.isEmpty || !canShowOff(context)) return;
      _act(widget.tiles[_turn++ % widget.tiles.length].art).currentState?.play();
      if (_turn > 12) t.cancel(); // somebody left the phone on the table
    }));
  }

  @override
  void dispose() {
    for (final c in _cues) {
      c.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
        child: RepaintBoundary(child: LayoutBuilder(builder: (context, c) {
          final tiles = widget.tiles, row = c.maxWidth >= 720 ? tiles.length : min(4, tiles.length);
          final w = min(120.0, (c.maxWidth - 10 * (row - 1)) / row - .01);
          return Wrap(spacing: 10, runSpacing: 14, children: [
            for (final t in tiles)
              SizedBox(
                width: w,
                child: Semantics(
                  button: true,
                  child: Press(
                    depth: .08,
                    onDown: () => _act(t.art).currentState?.play(),
                    child: InkWell(
                    borderRadius: PRadius.all(18),
                    onTap: () => t.route == '/housing' || t.route == '/market' ? context.go(t.route) : context.push(t.route),
                    child: Column(children: [
                      Container(
                        height: 68,
                        decoration: BoxDecoration(color: t.kind.pop, borderRadius: PRadius.all(18)),
                        child: Stack(children: [
                          Center(child: KindArt(t.art, key: _act(t.art), deep: t.kind.deep)),
                          if (t.soon)
                            Positioned(
                              right: 5,
                              top: 5,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(color: PColors.paper, borderRadius: PRadius.all(6)),
                                child: Text('Soon', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: t.kind.deep)),
                              ),
                            ),
                        ]),
                      ),
                      const SizedBox(height: 6),
                      FittedBox(fit: BoxFit.scaleDown, child: Text(t.label, maxLines: 1, style: context.text.titleSmall)),
                    ]),
                  ),
                  ),
                ),
              ),
          ]);
        })),
      );
}

/// A row of wide cards for lodges, events, services, kitchens and roommates.
class HomeRail extends StatelessWidget {
  const HomeRail(this.posts, {super.key});
  final List<HomePost> posts;

  @override
  Widget build(BuildContext context) {
    final grow = MediaQuery.textScalerOf(context).scale(14) / 14;
    return SizedBox(
      height: 170 + 46 * grow,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: PSpace.page,
        itemCount: posts.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, i) => Enter(id: 'rail:${posts[i].id}', index: i, child: _RailCard(posts[i])),
      ),
    );
  }
}

class _RailCard extends StatelessWidget {
  const _RailCard(this.p);
  final HomePost p;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 232,
        child: Semantics(
          button: true,
          child: Press(
            child: InkWell(
            borderRadius: PRadius.all(16),
            onTap: () => openHomePost(context, p),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                height: 160,
                child: Stack(fit: StackFit.expand, children: [
                  FlyFrom(id: p.id, url: p.photo, radius: 16, child: ClipRRect(borderRadius: PRadius.all(16), child: _photo(p))),
                  if (p.boosted) const Positioned(left: 8, top: 8, child: FeaturedSticker()),
                  if (p.day != null) Positioned(right: 8, top: 8, child: DayBlock(p.day!)),
                  Positioned(
                    left: 8,
                    bottom: 8,
                    right: 8,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(color: p.kind.pop, borderRadius: PRadius.all(10)),
                        child: Text(p.price, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: PColors.ink)),
                      ),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 8),
              Row(children: [
                Flexible(child: Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleMedium)),
                if (p.verified) Padding(padding: const EdgeInsets.only(left: 4), child: Icon(Icons.verified_rounded, size: 15, color: context.plaza.verified, semanticLabel: 'Verified')),
              ]),
              const SizedBox(height: 2),
              Text(p.about, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall),
            ]),
          ),
          ),
        ),
      );
}

/// One bright line that asks for a post.
class PostStrip extends StatelessWidget {
  const PostStrip({super.key, required this.kind, required this.title, required this.sub, required this.action, required this.onTap});
  final PostKind kind;
  final String title, sub, action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 28, 16, 0),
        child: Semantics(
          button: true,
          child: Press(
            child: Material(
            color: kind.pop,
            borderRadius: PRadius.all(20),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title, style: signFont(21)),
                      const SizedBox(height: 4),
                      Text(sub, style: context.text.bodyMedium?.copyWith(color: PColors.ink)),
                    ]),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(color: kind.deep, borderRadius: PRadius.all(14)),
                    child: Text(action, style: context.text.labelLarge?.copyWith(color: Colors.white)),
                  ),
                ]),
              ),
            ),
          ),
          ),
        ),
      );
}
