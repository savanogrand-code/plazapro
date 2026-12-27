import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show Uint8List, kIsWeb;
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../../core/theme/theme.dart';
import '../../core/utils/voice_note.dart';

const maxVoiceNote = Duration(minutes: 2);

/// Takes the place of the message box while a voice note is recorded. It can be heard before it's sent.
class VoiceRecorderBar extends StatefulWidget {
  const VoiceRecorderBar({super.key, required this.onSend, required this.onClose});

  /// The sound, and the ending of its file: m4a or webm.
  final void Function(Uint8List bytes, String ending) onSend;

  /// With words to show when something went wrong.
  final void Function([String? problem]) onClose;
  @override
  State<VoiceRecorderBar> createState() => _VoiceRecorderBarState();
}

class _VoiceRecorderBarState extends State<VoiceRecorderBar> {
  final _mic = AudioRecorder();
  final _watch = Stopwatch();
  AudioPlayer? _player;
  Timer? _tick;
  late final AppLifecycleListener _life;
  String _ending = 'm4a';
  String? _file; // set once recording has stopped
  bool _playing = false, _busy = false;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onHide: () => _stop()); // a call came in, or they left the app: keep what there is
    _start();
  }

  @override
  void dispose() {
    _life.dispose();
    _tick?.cancel();
    _player?.dispose();
    // Lets go of the microphone, and of the file when it wasn't stopped
    _mic.cancel().catchError((_) {}).whenComplete(_mic.dispose);
    super.dispose();
  }

  Future<void> _start() async {
    try {
      if (!await _mic.hasPermission()) return _close('Plaza needs your microphone for this. Allow it in your ${kIsWeb ? 'browser' : 'phone'} settings.');
      // Every phone plays m4a. Browsers that can't make it use webm.
      final aac = !kIsWeb || await _mic.isEncoderSupported(AudioEncoder.aacLc);
      _ending = aac ? 'm4a' : 'webm';
      final path = kIsWeb ? '' : '${(await getTemporaryDirectory()).path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      if (!mounted) return;
      await _mic.start(RecordConfig(encoder: aac ? AudioEncoder.aacLc : AudioEncoder.opus, bitRate: 40000, numChannels: 1, echoCancel: true, noiseSuppress: true), path: path);
      if (!mounted) return;
      _watch.start();
      _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
        if (_watch.elapsed >= maxVoiceNote) _stop();
        if (mounted) setState(() {});
      });
      setState(() {});
    } catch (_) {
      _close("Your microphone didn't start. Close other apps that use it and try again.");
    }
  }

  void _close([String? problem]) {
    if (mounted) widget.onClose(problem);
  }

  Future<void> _stop() async {
    if (!_watch.isRunning) return;
    _watch.stop();
    _tick?.cancel();
    try {
      final f = await _mic.stop();
      if (!mounted) return;
      if (f == null) return _close('That voice note was lost. Record it again.');
      setState(() => _file = f);
    } catch (_) {
      _close('That voice note was lost. Record it again.');
    }
  }

  Future<void> _send() async {
    if (_busy) return;
    setState(() => _busy = true);
    if (_watch.elapsed < const Duration(seconds: 1)) return _close('That was too short. Record it again.');
    await _stop();
    if (!mounted || _file == null) return;
    try {
      final bytes = await XFile(_file!).readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) return _close('That voice note was lost. Record it again.');
      widget.onSend(bytes, _ending);
      widget.onClose();
    } catch (_) {
      _close('That voice note was lost. Record it again.');
    }
  }

  Future<void> _listen() async {
    final p = _player ??= AudioPlayer()..onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playing = false);
    });
    try {
      if (_playing) {
        await p.pause();
      } else {
        await p.play(kIsWeb ? UrlSource(_file!) : DeviceFileSource(_file!));
      }
      if (mounted) setState(() => _playing = !_playing);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final done = _file != null, on = _watch.isRunning;
    return Row(children: [
      IconButton(tooltip: 'Delete voice note', onPressed: () => _close(), icon: Icon(Icons.delete_outline_rounded, color: context.colors.error)),
      Expanded(
        child: Row(children: [
          if (done)
            IconButton(tooltip: _playing ? 'Pause' : 'Listen first', onPressed: _listen, icon: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 28))
          else
            Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Icon(Icons.fiber_manual_record_rounded, size: 16, color: on ? context.colors.error : context.plaza.line)),
          Text(clock(_watch.elapsed), style: context.text.titleMedium),
          const SizedBox(width: 10),
          Flexible(child: Text(done ? 'Ready to send' : on ? 'Recording' : 'Getting ready', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(color: context.plaza.muted))),
        ]),
      ),
      if (on) IconButton(tooltip: 'Stop recording', onPressed: _stop, icon: const Icon(Icons.stop_circle_outlined, size: 28)),
      const SizedBox(width: 6),
      IconButton.filled(tooltip: 'Send voice note', onPressed: (on || done) && !_busy ? _send : null, icon: const Icon(Icons.arrow_upward_rounded)),
    ]);
  }
}
