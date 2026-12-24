import 'dart:async';
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/data/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/ui.dart';

/// One photo in a tile. Bundled photos are illustrations, so they carry only a
/// general label; a title and price appear only on real listings.
class ShowcaseSlide {
  const ShowcaseSlide.asset(this.asset, this.label) : url = null;
  const ShowcaseSlide.listing(this.url, this.label) : asset = null;
  final String? asset, url;
  final String label;
}

const _bundled = <List<ShowcaseSlide>>[
  [
    ShowcaseSlide.asset('assets/welcome/room_furnished.jpg', 'Rooms'),
    ShowcaseSlide.asset('assets/welcome/lodge_outside.jpg', 'Lodges'),
    ShowcaseSlide.asset('assets/welcome/room_empty.jpg', 'Self contains'),
  ],
  [ShowcaseSlide.asset('assets/welcome/fashion.jpg', 'Clothes and shoes')],
  [ShowcaseSlide.asset('assets/welcome/laptop.jpg', 'Phones and laptops')],
  [ShowcaseSlide.asset('assets/welcome/fan.jpg', 'Things for your room')],
];

const _marketTiles = <List<String>>[
  ['fashion'],
  ['electronics', 'laptops'],
  ['furniture', 'home_appliances', 'appliances'],
];

final _notForFrontPage = RegExp(
  r'\b(undies|underwear|pant(y|ies)|bras?|boxers?|briefs|lingerie|thongs?|bikinis?)\b',
  caseSensitive: false,
);

/// Listings that may appear on the front page: for sale, with a photo, and not intimate wear.
/// Photos still hosted on the old cloud project no longer load, so those are skipped.
bool isFrontPageItem(MarketItem m) =>
    !m.isSold &&
    (m.cover?.isNotEmpty ?? false) &&
    !m.cover!.contains('.supabase.co/') && !_notForFrontPage.hasMatch('${m.title} ${m.description ?? ''}');

/// Bundled photos first so the screen paints at once, then up to four live
/// listings per market tile.
List<List<ShowcaseSlide>> buildShowcase(List<MarketItem> items) => [
      _bundled.first,
      for (final (i, cats) in _marketTiles.indexed)
        [
          ..._bundled[i + 1],
          for (final m in items.where((m) => cats.contains(m.category) && isFrontPageItem(m)).take(4))
            ShowcaseSlide.listing(m.cover, '${naira(m.price)} · ${m.title}'),
        ],
    ];

final _showcaseProvider = FutureProvider.autoDispose(
  (ref) async => buildShowcase([for (final r in await ref.watch(repoProvider).market(limit: 80)) MarketItem.fromJson(r)]),
);

/// Four photo tiles. One moves on every few seconds; tap or swipe any of them
/// to change it yourself.
class WelcomeShowcase extends ConsumerStatefulWidget {
  const WelcomeShowcase({super.key});
  @override
  ConsumerState<WelcomeShowcase> createState() => _WelcomeShowcaseState();
}

class _WelcomeShowcaseState extends ConsumerState<WelcomeShowcase> {
  final _tiles = List.generate(4, (_) => GlobalKey<_TileState>());
  Timer? _timer;
  int _next = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    // People who ask their device for less motion change photos by hand only.
    if (MediaQuery.disableAnimationsOf(context)) return;
    _timer = Timer.periodic(const Duration(milliseconds: 2500), (_) {
      _tiles[_next].currentState?.autoAdvance();
      _next = (_next + 1) % _tiles.length;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slides = ref.watch(_showcaseProvider).value ?? _bundled;
    Widget row(int a) => Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: _Tile(key: _tiles[a], slides: slides[a])),
            const SizedBox(width: 10),
            Expanded(child: _Tile(key: _tiles[a + 1], slides: slides[a + 1])),
          ]),
        );
    return Column(children: [row(0), const SizedBox(height: 10), row(2)]);
  }
}

class _Tile extends StatefulWidget {
  const _Tile({super.key, required this.slides});
  final List<ShowcaseSlide> slides;
  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> {
  static const _start = 1000; // large offset so people can swipe back as well
  late final _pages = PageController(initialPage: _start * widget.slides.length);
  late int _page = _start * widget.slides.length;
  DateTime _touched = DateTime.fromMillisecondsSinceEpoch(0);

  ShowcaseSlide _slide(int page) => widget.slides[page % widget.slides.length];

  @override
  void didUpdateWidget(_Tile old) {
    super.didUpdateWidget(old);
    // Live listings arrived: stay on the photo being shown.
    if (old.slides.length != widget.slides.length && _pages.hasClients) {
      final at = _page % old.slides.length;
      _page = _start * widget.slides.length + at;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pages.hasClients) _pages.jumpToPage(_page);
      });
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void autoAdvance() {
    if (DateTime.now().difference(_touched) > const Duration(seconds: 8)) _advance();
  }

  void _advance() {
    if (widget.slides.length < 2 || !_pages.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) return _pages.jumpToPage(_page + 1);
    _pages.animateToPage(_page + 1, duration: const Duration(milliseconds: 450), curve: Curves.easeInOut);
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: '${_slide(_page).label}. Tap for the next photo',
        excludeSemantics: true,
        onTap: _advance,
        child: Listener(
          onPointerDown: (_) => _touched = DateTime.now(),
          child: GestureDetector(
            onTap: _advance,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: PRadius.all(PRadius.md),
                  child: ScrollConfiguration(
                    behavior: ScrollConfiguration.of(context).copyWith(
                      scrollbars: false,
                      dragDevices: PointerDeviceKind.values.toSet(),
                    ),
                    child: PageView.builder(
                      controller: _pages,
                      onPageChanged: (p) => setState(() => _page = p),
                      itemBuilder: (_, i) {
                        final s = _slide(i);
                        return s.asset != null
                            ? Image.asset(s.asset!, fit: BoxFit.cover, width: double.infinity, height: double.infinity)
                            : SizedBox.expand(child: NetImage(s.url));
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(_slide(_page).label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleSmall),
            ]),
          ),
        ),
      );
}
