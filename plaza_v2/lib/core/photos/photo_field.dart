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
    return (await ImagePicker().retrieveLostData()).files ?? const [];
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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _set,
        builder: (context, _) => SizedBox(
          height: 104,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final (i, p) in _set.items.indexed) Padding(padding: const EdgeInsets.only(right: 10), child: _tile(context, p, i)),
            if (!_set.isFull)
              Semantics(
                button: true,
                label: 'Add photos',
                excludeSemantics: true,
                onTap: widget.enabled ? _pick : null,
                child: InkWell(
                  onTap: widget.enabled ? _pick : null,
                  borderRadius: PRadius.all(PRadius.md),
                  child: Container(
                    width: 104,
                    decoration: BoxDecoration(
                      color: context.plaza.accentSoft,
                      borderRadius: PRadius.all(PRadius.md),
                      border: Border.all(color: context.plaza.accentText.withValues(alpha: .4)),
                    ),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Icons.add_a_photo_outlined, color: context.plaza.accentText),
                      const SizedBox(height: 4),
                      Text('${_set.items.length}/${_set.max}', style: context.text.titleSmall?.copyWith(color: context.plaza.accentText)),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      );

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
            borderRadius: PRadius.all(PRadius.md),
            child: SizedBox.square(
              dimension: 104,
              child: Stack(fit: StackFit.expand, children: [
                if (p.bytes != null)
                  Image.memory(p.bytes!, fit: BoxFit.cover, cacheWidth: 312, gaplessPlayback: true)
                else if (p.url != null)
                  NetImage(p.url)
                else
                  ColoredBox(color: context.plaza.sunken),
                if (busy || failed) const ColoredBox(color: Colors.black38),
                if (busy) const Center(child: SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))),
                if (failed) const Center(child: Icon(Icons.cloud_off_rounded, color: Colors.white)),
                if (i == 0)
                  const Align(
                    alignment: Alignment.bottomCenter,
                    child: ColoredBox(
                      color: Colors.black54,
                      child: SizedBox(
                        width: double.infinity,
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 3),
                          child: Text('Cover', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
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
                padding: EdgeInsets.fromLTRB(12, 5, 5, 12),
                child: CircleAvatar(radius: 12, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 14, color: Colors.white)),
              ),
            ),
          ),
        ),
    ]);
  }
}
