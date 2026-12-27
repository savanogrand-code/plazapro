import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/providers.dart';
import '../../core/utils/voice_note.dart';

/// A link to a private chat file. Voice notes fetch it before the tap, because iPhones only allow sound right after one.
final chatFileLinkProvider = FutureProvider.autoDispose.family<String, String>((ref, path) {
  final renew = Timer(const Duration(minutes: 50), ref.invalidateSelf);
  ref.onDispose(renew.cancel);
  return ref.watch(repoProvider).chatFileLink(path);
}, retry: (_, _) => null);

enum VoiceStatus { idle, loading, playing, paused, failed }

class VoiceState {
  const VoiceState({this.id, this.status = VoiceStatus.idle, this.position = Duration.zero, this.length = Duration.zero});

  /// The message being played.
  final String? id;
  final VoiceStatus status;
  final Duration position, length;

  VoiceState copyWith({VoiceStatus? status, Duration? position, Duration? length}) =>
      VoiceState(id: id, status: status ?? this.status, position: position ?? this.position, length: length ?? this.length);
}

/// One player for the open chat, so two notes never play at once. Leaving the chat stops it.
final voiceProvider = NotifierProvider.autoDispose<VoicePlayer, VoiceState>(VoicePlayer.new);

class VoicePlayer extends Notifier<VoiceState> {
  AudioPlayer? _player;

  @override
  VoiceState build() {
    ref.onDispose(() => _player?.dispose());
    return const VoiceState();
  }

  AudioPlayer _open() {
    final p = AudioPlayer();
    p.onPositionChanged.listen((d) {
      if (ref.mounted && state.status == VoiceStatus.playing) state = state.copyWith(position: d);
    }, onError: (_) {});
    p.onDurationChanged.listen((d) {
      // Recordings made in a browser don't say how long they are
      if (ref.mounted && d > Duration.zero) state = state.copyWith(length: d);
    }, onError: (_) {});
    p.onPlayerComplete.listen((_) {
      if (ref.mounted) state = state.copyWith(status: VoiceStatus.idle, position: Duration.zero);
    }, onError: (_) {});
    return p;
  }

  Future<void> toggle(String id, VoiceNote note) async {
    final same = state.id == id;
    if (same && state.status == VoiceStatus.loading) return;
    final player = _player ??= _open();
    if (same && state.status == VoiceStatus.playing) {
      state = state.copyWith(status: VoiceStatus.paused);
      return player.pause();
    }
    final resume = same && state.status == VoiceStatus.paused;
    state = resume ? state.copyWith(status: VoiceStatus.playing) : VoiceState(id: id, status: VoiceStatus.loading, length: same ? state.length : Duration.zero);
    bool current() => ref.mounted && state.id == id;
    try {
      if (resume) return await player.resume();
      await player.stop();
      final path = note.path;
      if (path != null && ref.read(chatFileLinkProvider(path)).hasError) ref.invalidate(chatFileLinkProvider(path));
      final String link = note.url ?? await ref.read(chatFileLinkProvider(path!).future);
      if (!current()) return; // another note was tapped meanwhile
      await player.play(UrlSource(link));
      if (current() && state.status == VoiceStatus.loading) state = state.copyWith(status: VoiceStatus.playing);
    } catch (_) {
      if (!current()) return;
      if (note.path != null) ref.invalidate(chatFileLinkProvider(note.path!));
      state = VoiceState(id: id, status: VoiceStatus.failed);
    }
  }

  /// Before the microphone opens.
  void hush() {
    if (state.status == VoiceStatus.playing || state.status == VoiceStatus.loading) state = state.copyWith(status: VoiceStatus.paused);
    _player?.pause().ignore();
  }

  Future<void> seek(Duration to) async {
    state = state.copyWith(position: to);
    await _player?.seek(to);
  }
}

class VoiceNotePlayer extends ConsumerWidget {
  const VoiceNotePlayer({super.key, required this.id, required this.note, required this.color});
  final String id;
  final VoiceNote note;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final soft = color.withValues(alpha: .7);
    if (!note.playable) {
      return Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.mic_off_outlined, size: 20, color: soft),
        const SizedBox(width: 8),
        Flexible(child: Text('Voice note not available', style: TextStyle(color: soft))),
      ]);
    }
    if (note.path != null) ref.listen(chatFileLinkProvider(note.path!), (_, _) {}, onError: (_, _) {});
    final all = ref.watch(voiceProvider);
    final v = all.id == id ? all : const VoiceState();
    final player = ref.read(voiceProvider.notifier);
    final playing = v.status == VoiceStatus.playing, known = v.length > Duration.zero;
    final active = playing || v.status == VoiceStatus.paused;
    final max = v.length.inMilliseconds.toDouble();

    return SizedBox(
      width: 236,
      child: Row(children: [
        SizedBox.square(
          dimension: 48,
          child: v.status == VoiceStatus.loading
              ? Padding(padding: const EdgeInsets.all(14), child: CircularProgressIndicator(strokeWidth: 2, color: color))
              : IconButton(
                  tooltip: playing ? 'Pause voice note' : 'Play voice note',
                  onPressed: () => player.toggle(id, note),
                  icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 30, color: color),
                ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: v.status == VoiceStatus.failed
              ? Text("Couldn't play this. Press play to try again.", style: TextStyle(fontSize: 13, color: color))
              : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(
                    height: 24,
                    child: SliderTheme(
                      data: SliderThemeData(
                        trackHeight: 3,
                        activeTrackColor: color,
                        thumbColor: color,
                        inactiveTrackColor: color.withValues(alpha: .25),
                        disabledActiveTrackColor: color,
                        disabledThumbColor: color,
                        disabledInactiveTrackColor: color.withValues(alpha: .25),
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                        overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
                      ),
                      child: Slider(
                        value: known ? v.position.inMilliseconds.toDouble().clamp(0, max) : 0,
                        max: known ? max : 1,
                        semanticFormatterCallback: (_) => clock(v.position),
                        onChanged: active && known ? (x) => player.seek(Duration(milliseconds: x.round())) : null,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: Text(
                      active ? (known ? '${clock(v.position)} / ${clock(v.length)}' : clock(v.position)) : (known ? clock(v.length) : 'Voice note'),
                      style: TextStyle(fontSize: 11, color: soft),
                    ),
                  ),
                ]),
        ),
      ]),
    );
  }
}
