import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../theme/theme.dart';
import '../theme/tokens.dart';
import '../widgets/ui.dart';
import 'photos.dart';

/// Camera or gallery on phones. A browser on a phone already offers both by itself.
Future<List<XFile>> pickPhotos(BuildContext context, {int room = 8}) async {
  final picker = ImagePicker();
  var source = ImageSource.gallery;
  if (!kIsWeb) {
    final choice = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('Take a photo'), onTap: () => Navigator.pop(c, ImageSource.camera)),
          ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Choose from gallery'), onTap: () => Navigator.pop(c, ImageSource.gallery)),
        ]),
      ),
    );
    if (choice == null) return const [];
    source = choice;
  }
  if (source == ImageSource.camera || room == 1) {
    final f = await picker.pickImage(source: source);
    return [?f];
  }
  return picker.pickMultiImage(limit: room);
}

/// Android may close Plaza while the camera is open. This gives back what was taken.
Future<List<XFile>> lostPhotos() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return const [];
  try {
    final lost = await ImagePicker().retrieveLostData();
    if (lost.type == RetrieveType.video) {
      lostVideo.value = lost.file;
      return const [];
    }
    return lost.files ?? const [];
  } catch (_) {
    return const [];
  }
}

/// The row of photos on a form: add, remove, and tap one to make it the cover.
class PhotoField extends StatefulWidget {
  const PhotoField({super.key, required this.photos, this.enabled = true});
  final PhotoSet photos;
  final bool enabled;
  @override
  State<PhotoField> createState() => _PhotoFieldState();
}

class _PhotoFieldState extends State<PhotoField> {
  PhotoSet get _set => widget.photos;

  @override
  void initState() {
    super.initState();
    lostPhotos().then((f) {
      if (mounted && f.isNotEmpty) _add(f);
    });
  }

  void _say(String s) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  }

  Future<void> _pick() async {
    final List<XFile> files;
    try {
      files = await pickPhotos(context, room: math.max(1, _set.max - _set.items.length));
    } catch (_) {
      return _say('Plaza can\'t open your photos. Allow photo and camera access in your phone settings.');
    }
    if (files.isNotEmpty) await _add(files);
  }

  Future<void> _add(List<XFile> files) async {
    final note = await _set.add(files);
    if (note != null) _say(note);
  }

  /// The cover is a big tile and the rest fill in around it, with as many columns as fit.
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _set,
        builder: (context, _) => LayoutBuilder(builder: (context, c) {
          const gap = 10.0;
          final w = c.maxWidth, items = _set.items;
          if (items.isEmpty) return SizedBox(height: 148, width: w, child: _addTile(context, big: true));
          if (_set.max == 1) return SizedBox(height: math.min(w * 9 / 16, 320), width: w, child: _tile(context, items.first, 0));
          final cols = (w / 116).floor().clamp(3, 5);
          final cell = (w - gap * (cols - 1)) / cols;
          final free = [for (var r = 0; r < 6; r++) for (var x = r < 2 ? 2 : 0; x < cols; x++) (x, r)];
          Widget at(Key key, (int, int) p, Widget child, {int wide = 1, int tall = 1}) => AnimatedPositioned(
                key: key,
                duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                left: p.$1 * (cell + gap),
                top: p.$2 * (cell + gap),
                width: cell * wide + gap * (wide - 1),
                height: cell * tall + gap * (tall - 1),
                child: child,
              );
          final used = items.length - 1 + (_set.isFull ? 0 : 1);
          final rows = used == 0 ? 2 : math.max(2, free[used - 1].$2 + 1);
          return SizedBox(
            height: rows * cell + (rows - 1) * gap,
            child: Stack(children: [
              for (final (i, p) in items.indexed)
                at(ObjectKey(p), i == 0 ? (0, 0) : free[i - 1], _tile(context, p, i), wide: i == 0 ? 2 : 1, tall: i == 0 ? 2 : 1),
              if (!_set.isFull) at(const ValueKey('add'), free[items.length - 1], _addTile(context), tall: items.length == 1 ? 2 : 1),
            ]),
          );
        }),
      );

  Widget _addTile(BuildContext context, {bool big = false}) {
    final color = context.plaza.accentText;
    return Semantics(
      container: true,
      button: true,
      label: _set.max == 1 ? 'Add a photo' : 'Add photos',
      excludeSemantics: true,
      onTap: widget.enabled ? _pick : null,
      child: Material(
        color: context.plaza.accentSoft,
        shape: RoundedRectangleBorder(borderRadius: PRadius.all(16), side: BorderSide(color: color, width: 1.8)),
        child: InkWell(
          onTap: widget.enabled ? _pick : null,
          borderRadius: PRadius.all(16),
          child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Padding(padding: const EdgeInsets.all(8), child: Column(children: [
            Icon(Icons.add_a_photo_rounded, color: color, size: big ? 38 : 28),
            const SizedBox(height: 8),
            Text(
              big ? (_set.max == 1 ? 'Add a photo' : 'Add up to ${_set.max} photos') : '${_set.items.length} of ${_set.max}',
              style: (big ? context.text.titleLarge : context.text.titleMedium)?.copyWith(color: color),
            ),
          ])))),
        ),
      ),
    );
  }

  Widget _tile(BuildContext context, PhotoItem p, int i) {
    final busy = p.state == PhotoState.preparing || p.state == PhotoState.uploading;
    final failed = p.state == PhotoState.failed;
    final tapCover = !widget.enabled || i == 0 || busy ? null : () => _set.makeCover(p);
    return Stack(children: [
      Semantics(
        container: true,
        button: tapCover != null,
        image: true,
        label: 'Photo ${i + 1}${i == 0 ? ', cover' : ''}${failed ? ", didn't upload" : ''}',
        hint: tapCover == null ? null : 'Make this the cover',
        child: GestureDetector(
          onTap: tapCover,
          child: ClipRRect(
            borderRadius: PRadius.all(16),
            child: SizedBox.expand(
              child: Stack(fit: StackFit.expand, children: [
                if (p.bytes != null)
                  Image.memory(p.bytes!, fit: BoxFit.cover, cacheWidth: i == 0 ? 900 : 360, gaplessPlayback: true)
                else if (p.url != null)
                  NetImage(p.url)
                else
                  ColoredBox(color: context.plaza.sunken),
                if (busy || failed) const ColoredBox(color: Colors.black38),
                if (busy) const Center(child: SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))),
                if (failed) const Center(child: Icon(Icons.cloud_off_rounded, color: Colors.white)),
                if (i == 0 && _set.max > 1)
                  const Align(
                    alignment: Alignment.bottomCenter,
                    child: ColoredBox(
                      color: Colors.black54,
                      child: SizedBox(
                        width: double.infinity,
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 6),
                          child: Text('Cover', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
      if (widget.enabled && p.state != PhotoState.uploading)
        Positioned(
          right: 0,
          top: 0,
          child: Semantics(
            container: true,
            button: true,
            label: 'Remove photo ${i + 1}',
            excludeSemantics: true,
            onTap: () => _set.remove(p),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _set.remove(p),
              child: const Padding(
                padding: EdgeInsets.fromLTRB(12, 7, 7, 12),
                child: CircleAvatar(radius: 14, backgroundColor: Colors.black87, child: Icon(Icons.close, size: 17, color: Colors.white)),
              ),
            ),
          ),
        ),
    ]);
  }
}
