import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/config/env.dart';
import '../../core/data/models/models.dart';
import '../../core/photos/encode_io.dart' if (dart.library.js_interop) '../../core/photos/encode_web.dart';
import '../../core/providers.dart';
import '../../core/theme/fonts.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/plaza_bar.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/utils/image_url.dart';
import '../../core/widgets/plaza_logo.dart';
import '../create/post_style.dart';
import 'whatsapp.dart';

Future<void> openStatusPicture(BuildContext context, Listing l) =>
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => StatusPictureScreen(l)));

enum StatusLook { bright, photo }

/// Shows the picture as it will be on a Status, and hands it to WhatsApp.
class StatusPictureScreen extends ConsumerStatefulWidget {
  const StatusPictureScreen(this.listing, {super.key});
  final Listing listing;

  @override
  ConsumerState<StatusPictureScreen> createState() => _StatusPictureState();
}

class _StatusPictureState extends ConsumerState<StatusPictureScreen> {
  final _paper = GlobalKey();
  StatusLook _look = StatusLook.bright;
  int _at = 0;
  final _photos = <int, MemoryImage>{};
  bool _loading = true, _failed = false, _busy = false;

  Listing get l => widget.listing;
  String get _section => l.kind == ListingKind.housing ? 'housing' : 'market';
  String get _link => '${Env.shareUrl}/$_section/${l.id}';

  @override
  void initState() {
    super.initState();
    _pick(0);
  }

  Future<void> _pick(int i) async {
    setState(() {
      _at = i;
      _loading = true;
      _failed = false;
    });
    try {
      await loadingFonts[rowdies]; // the lettering has to be there before it's on a picture
      if (l.photos.isNotEmpty && !_photos.containsKey(i)) {
        final r = await http.get(Uri.parse(optimizedImageUrl(l.photos[i], width: 1200))).timeout(const Duration(seconds: 30));
        if (r.statusCode != 200) throw Exception('${r.statusCode}');
        final image = MemoryImage(r.bodyBytes);
        var ok = true;
        if (!mounted) return;
        await precacheImage(image, context, onError: (_, _) => ok = false);
        if (!ok) throw Exception('not a picture');
        _photos[i] = image;
      }
      if (mounted && _at == i) setState(() => _loading = false);
    } catch (_) {
      if (mounted && _at == i) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  Future<void> _share(BuildContext button) async {
    final say = ScaffoldMessenger.of(context);
    final box = button.findRenderObject() as RenderBox?;
    final at = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    setState(() => _busy = true);
    try {
      final drawn = await (_paper.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 3); // 1080 × 1920
      final png = (await drawn.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      drawn.dispose();
      final jpeg = await toJpeg(png, 1920); // a third of the size to send
      final name = 'plaza-status.${jpeg == null ? 'png' : 'jpg'}';
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(jpeg ?? png, mimeType: jpeg == null ? 'image/png' : 'image/jpeg', name: name)],
        fileNameOverrides: [name],
        text: '${l.title.trim()} · ${naira(l.price)}\n$_link',
        sharePositionOrigin: at,
      ));
    } catch (_) {
      say.showSnackBar(const SnackBar(content: Text("Couldn't make the picture. Please try again.")));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserIdProvider), shop = me == null ? null : ref.watch(shopProvider(me)).value;
    final ready = !_loading && !_failed;
    return Scaffold(
      appBar: PlazaBar(
        leading: IconButton(tooltip: 'Close', icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(context)),
        title: const Text('Status picture'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Column(children: [
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 9 / 16,
                      child: ClipRRect(
                        borderRadius: PRadius.all(18),
                        child: ready
                            ? Semantics(
                                image: true,
                                label: 'Your Status picture: ${l.title}, ${naira(l.price)}',
                                child: ExcludeSemantics(
                                  child: FittedBox(
                                    child: RepaintBoundary(key: _paper, child: StatusPaper(listing: l, photo: _photos[_at], look: _look, link: shop?.link)),
                                  ),
                                ),
                              )
                            : ColoredBox(
                                color: context.plaza.sunken,
                                child: Center(
                                  child: _failed
                                      ? Padding(
                                          padding: const EdgeInsets.all(16),
                                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                                            Text("Couldn't load the photo", textAlign: TextAlign.center, style: context.text.titleMedium),
                                            TextButton(onPressed: () => _pick(_at), child: const Text('Try again')),
                                          ]),
                                        )
                                      : const CircularProgressIndicator(),
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 4, alignment: WrapAlignment.center, children: [
                  if (l.photos.isNotEmpty)
                    for (final (k, name) in const [(StatusLook.bright, 'Bright'), (StatusLook.photo, 'Big photo')])
                      ChoiceChip(label: Text(name), selected: _look == k, onSelected: (_) => setState(() => _look = k)),
                  if (l.photos.length > 1) ActionChip(avatar: const Icon(Icons.autorenew_rounded, size: 18), label: const Text('Next photo'), onPressed: _loading ? null : () => _pick((_at + 1) % l.photos.length)),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    flex: 3,
                    child: Builder(
                      builder: (c) => FilledButton.icon(
                        onPressed: ready && !_busy ? () => _share(c) : null,
                        icon: const Icon(Icons.ios_share_rounded, size: 20),
                        label: Text(_busy ? 'One moment…' : 'Share'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: OutlinedButton(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: _link));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(const SnackBar(content: Text('Link copied. Paste it as the caption.')));
                        }
                      },
                      child: const Text('Copy link'),
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                Text("Choose WhatsApp, then My status. If the link isn't in the caption, paste it.", textAlign: TextAlign.center, style: context.text.bodySmall),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// 360 × 640, drawn three times as large. WhatsApp puts the name over the top and the reply box over the bottom,
/// so words stay clear of both.
class StatusPaper extends StatelessWidget {
  const StatusPaper({super.key, required this.listing, required this.look, this.photo, this.link});
  final Listing listing;
  final StatusLook look;
  final ImageProvider? photo;
  final String? link;

  @override
  Widget build(BuildContext context) {
    final home = listing.kind == ListingKind.housing, k = home ? PostKind.place : PostKind.item;
    final big = look == StatusLook.photo && photo != null;
    final place = listing.place?.trim() ?? '';
    final words = big ? Colors.white : PColors.ink;
    final l = listing, price = l is HousingListing ? '${naira(l.price)} ${rentPeriodLabel(l.rentPeriod)}' : naira(l.price);

    Widget line(String s, TextStyle style, {int lines = 1}) => Text(s, maxLines: lines, overflow: TextOverflow.ellipsis, style: style);
    final tag = DecoratedBox(
      decoration: BoxDecoration(color: big ? k.pop : k.deep, borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 9),
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(price, style: signFont(34, color: big ? PColors.ink : Colors.white))),
      ),
    );
    final about = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      line(listing.title.trim(), signFont(27, color: words, height: 1.15), lines: 2),
      if (place.isNotEmpty) ...[
        const SizedBox(height: 6),
        Row(children: [
          Icon(Icons.place_rounded, size: 18, color: words),
          const SizedBox(width: 4),
          Expanded(child: line(place, TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: words))),
        ]),
      ],
    ]);
    final foot = Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        const PlazaMark(size: 34),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(home ? 'See all the photos on Plaza' : 'Get it on Plaza', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: PColors.ink)),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(link == null ? 'plazapro.shop' : '${Uri.parse(Env.shareUrl).host}/shop/$link', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: PColors.amberInk)),
            ),
          ]),
        ),
      ]),
    );

    return MediaQuery.withNoTextScaling(
      child: DefaultTextStyle.merge(
        style: const TextStyle(decoration: TextDecoration.none),
        child: SizedBox(
          width: 360,
          height: 640,
          child: big
              ? Stack(fit: StackFit.expand, children: [
                  Image(image: photo!, fit: BoxFit.cover, gaplessPlayback: true),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, .16, .42, .72, 1], colors: [Color(0x66000000), Color(0x00000000), Color(0x00000000), Color(0xB3000000), Color(0xE6000000)]),
                    ),
                  ),
                  Positioned(
                    left: 22,
                    right: 22,
                    bottom: 78,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [tag, const SizedBox(height: 14), about, const SizedBox(height: 16), foot]),
                  ),
                ])
              : ColoredBox(
                  color: k.pop,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 72, 22, 78),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 26),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: Colors.white, width: 6),
                                image: photo == null ? null : DecorationImage(image: photo!, fit: BoxFit.cover),
                              ),
                              child: photo == null ? Icon(home ? Icons.apartment_rounded : Icons.storefront_rounded, size: 110, color: k.deep) : null,
                            ),
                          ),
                          Positioned(left: 14, right: 14, bottom: 0, child: Align(alignment: Alignment.centerLeft, child: Transform.rotate(angle: -.035, child: tag))),
                        ]),
                      ),
                      const SizedBox(height: 14),
                      about,
                      const SizedBox(height: 16),
                      foot,
                    ]),
                  ),
                ),
        ),
      ),
    );
  }
}
