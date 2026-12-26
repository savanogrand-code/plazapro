import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../config/env.dart';
import '../photos/photos.dart';
import '../theme/theme.dart';
import '../theme/tokens.dart';
import '../widgets/ui.dart';
import '../../features/video/tour_player.dart' deferred as player;

/// Cloudinary takes videos up to this size.
const maxTourBytes = 100 * 1024 * 1024;

const _mark = '/video/upload/';
String? _cdnRest(String url) {
  final home = 'https://res.cloudinary.com/${Env.cloudinaryCloudName}$_mark';
  return url.startsWith(home) ? url.substring(home.length) : null;
}

/// A video is only played from the two places Plaza keeps them.
bool isOurVideo(String? url) =>
    url != null && !url.contains(RegExp(r'[?#\s]|\.\.')) && (_cdnRest(url) != null || url.startsWith('${Env.supabaseUrl}/storage/v1/object/public/listing-'));

/// The same video, cut down for a phone: a 92 MB one becomes about 5 MB, and iPhone videos play on every phone.
/// Null when there is no smaller copy.
String? lightTour(String url) => switch (_cdnRest(url)) {
      final r? => 'https://res.cloudinary.com/${Env.cloudinaryCloudName}$_mark' 'f_mp4,vc_h264,q_auto,c_limit,w_720,h_1280/${r.replaceFirst(RegExp(r'\.\w+$'), '')}.mp4',
      null => null,
    };

/// A picture from the first second of it.
String? tourPoster(String? url) => switch (url == null ? null : _cdnRest(url)) {
      final r? => 'https://res.cloudinary.com/${Env.cloudinaryCloudName}$_mark' 'so_1,f_jpg,q_auto,c_limit,w_640/${r.replaceFirst(RegExp(r'\.\w+$'), '')}.jpg',
      null => null,
    };

Future<void> openTour(BuildContext context, String url, String title) async {
  await player.loadLibrary();
  if (!context.mounted) return;
  await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => player.TourPlayer(url: url, title: title)));
}

/// The video on a post: a picture from it with a play button. Nothing big is downloaded before the tap.
class TourCard extends StatelessWidget {
  const TourCard({super.key, required this.url, required this.title});
  final String url, title;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Play the video walkthrough',
        excludeSemantics: true,
        onTap: () => openTour(context, url, title),
        child: Material(
          color: PColors.ink,
          borderRadius: PRadius.all(PRadius.lg),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => openTour(context, url, title),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(fit: StackFit.expand, children: [
                if (tourPoster(url) case final p?) IgnorePointer(child: NetImage(p, icon: Icons.videocam_rounded)),
                const IgnorePointer(child: ColoredBox(color: Color(0x33000000))),
                const IgnorePointer(
                  child: Center(child: CircleAvatar(radius: 32, backgroundColor: Colors.white, child: Icon(Icons.play_arrow_rounded, size: 42, color: PColors.ink))),
                ),
              ]),
            ),
          ),
        ),
      );
}

/// On the photo of a post that has a video.
class VideoSticker extends StatelessWidget {
  const VideoSticker({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: .66), borderRadius: PRadius.all(8)),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.play_arrow_rounded, size: 14, color: Colors.white),
          SizedBox(width: 2),
          Text('Video', textScaler: TextScaler.noScaling, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white)),
        ]),
      );
}

/// The video on a form. Like the photos, nothing is sent before the person posts.
class TourVideo extends ChangeNotifier {
  TourVideo(this.url);
  String? url;
  XFile? file;
  int bytes = 0;

  /// How far the upload is, from 0 to 1. Null when it isn't running.
  double? progress;
  bool _gone = false;

  bool get isEmpty => url == null && file == null;

  void _tell() {
    if (!_gone) notifyListeners();
  }

  Future<void> choose(XFile f) async {
    final int n;
    try {
      n = await f.length();
    } catch (_) {
      throw const PhotoProblem("We couldn't open that video. Choose it again.");
    }
    final name = f.name.toLowerCase();
    if (!(f.mimeType?.startsWith('video/') ?? false) && !RegExp(r'\.(mp4|mov|m4v|webm|3gp|mkv)$').hasMatch(name)) throw const PhotoProblem("That isn't a video. Choose another one.");
    if (n == 0) throw const PhotoProblem("We couldn't open that video. Choose it again.");
    if (n > maxTourBytes) throw PhotoProblem('That video is ${n ~/ 1000000} MB. Choose one under 100 MB, or film a shorter one.');
    file = f;
    bytes = n;
    url = null;
    _tell();
  }

  void remove() {
    url = file = null;
    _tell();
  }

  /// Returns the link, sending the video first if it isn't up yet.
  Future<String?> upload(Future<String> Function(XFile file, ValueChanged<double> progress) send) async {
    final f = file;
    if (f == null) return url;
    progress = 0;
    _tell();
    try {
      url = await send(f, (p) {
        progress = p;
        _tell();
      });
      file = null;
      return url;
    } catch (e) {
      debugPrint('video upload failed: $e');
      throw const PhotoProblem("The video didn't upload. Try again on a better connection, or remove it and add it later. Everything else is kept.");
    } finally {
      progress = null;
      _tell();
    }
  }

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }
}

class TourField extends StatefulWidget {
  const TourField({super.key, required this.tour, this.enabled = true});
  final TourVideo tour;
  final bool enabled;
  @override
  State<TourField> createState() => _TourFieldState();
}

class _TourFieldState extends State<TourField> {
  @override
  void initState() {
    super.initState();
    lostVideo.addListener(_found);
    _found();
  }

  @override
  void dispose() {
    lostVideo.removeListener(_found);
    super.dispose();
  }

  void _found() {
    final f = lostVideo.value;
    if (f == null) return;
    lostVideo.value = null;
    _use(f);
  }

  void _say(String s) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  }

  Future<void> _use(XFile f) async {
    try {
      await widget.tour.choose(f);
      if (mounted) ScaffoldMessenger.of(context).hideCurrentSnackBar();
    } on PhotoProblem catch (e) {
      _say(e.message);
    }
  }

  Future<void> _pick() async {
    var source = ImageSource.gallery;
    if (!kIsWeb) {
      final choice = await showModalBottomSheet<ImageSource>(
        context: context,
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(leading: const Icon(Icons.videocam_outlined), title: const Text('Film it now'), onTap: () => Navigator.pop(c, ImageSource.camera)),
            ListTile(leading: const Icon(Icons.video_library_outlined), title: const Text('Choose from gallery'), onTap: () => Navigator.pop(c, ImageSource.gallery)),
          ]),
        ),
      );
      if (choice == null) return;
      source = choice;
    }
    final XFile? f;
    try {
      f = await ImagePicker().pickVideo(source: source, maxDuration: const Duration(minutes: 2));
    } catch (_) {
      return _say("Plaza can't open your videos. Allow photo and camera access in your phone settings.");
    }
    if (f != null) await _use(f);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.tour,
        builder: (context, _) {
          final t = widget.tour, color = context.plaza.accentText;
          final shape = RoundedRectangleBorder(borderRadius: PRadius.all(16), side: BorderSide(color: color, width: 1.8));
          if (t.isEmpty) {
            return Material(
              color: context.plaza.accentSoft,
              shape: shape,
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: Icon(Icons.videocam_rounded, size: 32, color: color),
                title: Text('Add a video', style: context.text.titleMedium?.copyWith(color: color)),
                subtitle: const Text('Walk from the gate to the room. Up to 2 minutes.'),
                onTap: widget.enabled ? _pick : null,
              ),
            );
          }
          final p = t.progress;
          return Material(
            color: context.colors.surface,
            shape: RoundedRectangleBorder(borderRadius: PRadius.all(16), side: BorderSide(color: context.plaza.line, width: 1.5)),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              ListTile(
                contentPadding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                leading: Icon(Icons.videocam_rounded, size: 32, color: color),
                title: const Text('Your video'),
                subtitle: Text(p != null ? 'Uploading…' : t.file != null ? '${(t.bytes / 1000000).clamp(.1, 999).toStringAsFixed(t.bytes < 1e7 ? 1 : 0)} MB, sent when you post' : 'On your post'),
                trailing: widget.enabled ? IconButton(tooltip: 'Remove the video', icon: const Icon(Icons.close_rounded), onPressed: t.remove) : null,
              ),
              // Browsers don't say how far they are
              if (p != null) LinearProgressIndicator(value: kIsWeb ? null : p, minHeight: 6, semanticsLabel: 'Video uploaded'),
            ]),
          );
        },
      );
}
