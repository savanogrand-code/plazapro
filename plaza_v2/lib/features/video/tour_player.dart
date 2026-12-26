import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';
import '../../core/theme/theme.dart';
import '../../core/utils/voice_note.dart' show clock;
import '../../core/video/tour.dart';

/// Plays a walkthrough on the whole screen. Tries the small copy first and the original if that one can't play.
class TourPlayer extends StatefulWidget {
  const TourPlayer({super.key, required this.url, required this.title});
  final String url, title;
  @override
  State<TourPlayer> createState() => _TourPlayerState();
}

class _TourPlayerState extends State<TourPlayer> {
  VideoPlayerController? _video;
  bool _failed = false, _bars = true;
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    _hide?.cancel();
    _video?.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    setState(() => _failed = false);
    for (final link in [?lightTour(widget.url), widget.url]) {
      final v = VideoPlayerController.networkUrl(Uri.parse(link));
      try {
        // The first person to play a new video waits while the small copy is made
        await v.initialize().timeout(const Duration(seconds: 45));
        if (!mounted) return unawaited(v.dispose());
        setState(() => _video = v);
        _hideSoon();
        await v.play().catchError((_) {}); // a browser may want a tap first
        return;
      } catch (_) {
        unawaited(v.dispose());
        if (!mounted) return;
      }
    }
    setState(() => _failed = true);
  }

  void _hideSoon() {
    _hide?.cancel();
    _hide = Timer(const Duration(seconds: 3), () {
      if (mounted && (_video?.value.isPlaying ?? false)) setState(() => _bars = false);
    });
  }

  void _toggle() {
    final v = _video!;
    if (v.value.isPlaying) {
      v.pause();
      _hide?.cancel();
      setState(() => _bars = true);
    } else {
      if (v.value.position >= v.value.duration) v.seekTo(Duration.zero);
      v.play();
      _hideSoon();
    }
  }

  void _tapped() {
    setState(() => _bars = !_bars);
    if (_bars) _hideSoon();
  }

  @override
  Widget build(BuildContext context) {
    final v = _video;
    return Theme(
      data: Theme.of(context).copyWith(iconTheme: const IconThemeData(color: Colors.white)),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(fit: StackFit.expand, children: [
            if (v != null)
              Semantics(
                label: 'Video. Tap to show or hide the controls',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _tapped,
                  child: Center(child: AspectRatio(aspectRatio: v.value.aspectRatio, child: IgnorePointer(child: VideoPlayer(v)))),
                ),
              )
            else
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    if (_failed) ...[
                      const Icon(Icons.videocam_off_rounded, size: 44, color: Colors.white),
                      const SizedBox(height: 16),
                      Text("This video won't play", textAlign: TextAlign.center, style: context.text.titleLarge?.copyWith(color: Colors.white)),
                      const SizedBox(height: 6),
                      const Text('Check your connection and try again.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)),
                      const SizedBox(height: 20),
                      FilledButton(onPressed: _open, child: const Text('Try again')),
                    ] else ...[
                      const CircularProgressIndicator(color: Colors.white),
                      const SizedBox(height: 18),
                      const Text('Getting the video…', style: TextStyle(color: Colors.white)),
                    ],
                  ]),
                ),
              ),
            Align( // the way out never hides
                alignment: Alignment.topCenter,
                child: ColoredBox(
                  color: _bars || v == null ? Colors.black54 : Colors.transparent,
                  child: Row(children: [
                    IconButton(tooltip: 'Close', color: Colors.white, icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(context)),
                    if (_bars || v == null) Expanded(child: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleMedium?.copyWith(color: Colors.white))),
                    const SizedBox(width: 16),
                  ]),
                ),
              ),
            if (v != null && _bars)
              Align(
                alignment: Alignment.bottomCenter,
                child: ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable: v,
                  builder: (context, s, _) => ColoredBox(
                    color: Colors.black54,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
                      child: Row(children: [
                        IconButton(
                          tooltip: s.isPlaying ? 'Pause' : 'Play',
                          iconSize: 34,
                          color: Colors.white,
                          icon: Icon(s.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                          onPressed: _toggle,
                        ),
                        Text(clock(s.position), style: const TextStyle(color: Colors.white)),
                        Expanded(
                          child: SizedBox(height: 48, child: Slider(
                            value: s.position.inMilliseconds.clamp(0, s.duration.inMilliseconds).toDouble(),
                            max: s.duration.inMilliseconds < 1 ? 1 : s.duration.inMilliseconds.toDouble(),
                            activeColor: Colors.white,
                            inactiveColor: Colors.white30,
                            semanticFormatterCallback: (x) => clock(Duration(milliseconds: x.round())),
                            onChanged: (x) {
                              v.seekTo(Duration(milliseconds: x.round()));
                              _hideSoon();
                            },
                          )),
                        ),
                        Text(clock(s.duration), style: const TextStyle(color: Colors.white)),
                        IconButton(
                          tooltip: s.volume == 0 ? 'Sound on' : 'Sound off',
                          color: Colors.white,
                          icon: Icon(s.volume == 0 ? Icons.volume_off_rounded : Icons.volume_up_rounded),
                          onPressed: () => v.setVolume(s.volume == 0 ? 1 : 0),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
