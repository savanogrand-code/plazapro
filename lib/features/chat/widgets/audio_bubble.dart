import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The path of a voice note in the private `chat-media` bucket, or null if it's stored elsewhere.
/// Also works for old messages, whose links name the previous server.
String? chatMediaPath(String url) {
  final i = url.indexOf('/chat-media/');
  return i < 0 ? null : Uri.decodeComponent(url.substring(i + 12).split('?').first);
}

/// Global voice coordinator to ensure only one audio note plays at a time
/// and avoids allocating multiple native audio tracks.
class PlazaVoiceCoordinator {
  static final PlazaVoiceCoordinator instance = PlazaVoiceCoordinator._();
  PlazaVoiceCoordinator._();

  final AudioPlayer player = AudioPlayer();
  String? activeUrl;
  void Function()? onStopListener;

  Future<void> play({
    required String url,
    required double rate,
    required void Function() onStop,
  }) async {
    if (activeUrl != null && activeUrl != url) {
      onStopListener?.call();
      await player.stop();
    }
    activeUrl = url;
    onStopListener = onStop;
    // The bucket is private, so its plain link never opens; ask for a short-lived one
    final path = chatMediaPath(url);
    final link = path == null ? url : await Supabase.instance.client.storage.from('chat-media').createSignedUrl(path, 3600);
    if (activeUrl != url) return; // another note was started meanwhile
    await player.play(UrlSource(link));
    await player.setPlaybackRate(rate);
  }

  Future<void> pause() async {
    await player.pause();
  }

  Future<void> seek(Duration position) async {
    await player.seek(position);
  }

  Future<void> setRate(double rate) async {
    await player.setPlaybackRate(rate);
  }

  void releaseIfActive(String url) {
    if (activeUrl == url) {
      player.stop();
      activeUrl = null;
      onStopListener = null;
    }
  }
}

class AudioBubble extends StatefulWidget {
  final String url;
  final bool isMe;

  const AudioBubble({
    super.key,
    required this.url,
    required this.isMe,
  });

  @override
  State<AudioBubble> createState() => _AudioBubbleState();
}

class _AudioBubbleState extends State<AudioBubble> {
  final PlazaVoiceCoordinator _coordinator = PlazaVoiceCoordinator.instance;
  bool _isPlaying = false;
  bool _isLoading = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  double _playbackRate = 1.0;

  StreamSubscription? _playerCompleteSubscription;
  StreamSubscription? _playerStateChangeSubscription;
  StreamSubscription? _positionSubscription;
  StreamSubscription? _durationSubscription;

  @override
  void initState() {
    super.initState();

    _playerCompleteSubscription = _coordinator.player.onPlayerComplete.listen((_) {
      if (!mounted) return;
      if (_coordinator.activeUrl == widget.url) {
        setState(() {
          _isPlaying = false;
          _position = Duration.zero;
        });
      }
    });

    _playerStateChangeSubscription = _coordinator.player.onPlayerStateChanged.listen((state) {
      if (!mounted) return;
      final isActive = _coordinator.activeUrl == widget.url;
      setState(() {
        _isPlaying = isActive && state == PlayerState.playing;
      });
    });

    _durationSubscription = _coordinator.player.onDurationChanged.listen((newDuration) {
      if (!mounted) return;
      if (_coordinator.activeUrl == widget.url) {
        setState(() {
          _duration = newDuration;
        });
      }
    });

    _positionSubscription = _coordinator.player.onPositionChanged.listen((newPosition) {
      if (!mounted) return;
      if (_coordinator.activeUrl == widget.url) {
        setState(() {
          _position = newPosition;
        });
      }
    });
  }

  @override
  void dispose() {
    _playerCompleteSubscription?.cancel();
    _playerStateChangeSubscription?.cancel();
    _positionSubscription?.cancel();
    _durationSubscription?.cancel();
    _coordinator.releaseIfActive(widget.url);
    super.dispose();
  }

  void _togglePlay() async {
    HapticFeedback.lightImpact();
    if (_isPlaying) {
      await _coordinator.pause();
      if (mounted) setState(() => _isPlaying = false);
    } else {
      setState(() => _isLoading = true);
      try {
        await _coordinator.play(
          url: widget.url,
          rate: _playbackRate,
          onStop: () {
            if (mounted) {
              setState(() {
                _isPlaying = false;
                _position = Duration.zero;
              });
            }
          },
        );
        if (mounted) setState(() => _isPlaying = true);
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  void _togglePlaybackRate() async {
    HapticFeedback.selectionClick();
    double nextRate;
    if (_playbackRate == 1.0) {
      nextRate = 1.5;
    } else if (_playbackRate == 1.5) {
      nextRate = 2.0;
    } else {
      nextRate = 1.0;
    }
    setState(() => _playbackRate = nextRate);
    if (_isPlaying && _coordinator.activeUrl == widget.url) {
      await _coordinator.setRate(nextRate);
    }
  }

  String _formatDuration(Duration d) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(d.inMinutes.remainder(60));
    final seconds = twoDigits(d.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final color = widget.isMe ? Colors.white : (isDark ? Colors.white : Colors.black87);
    final accentColor = widget.isMe ? Colors.white : theme.colorScheme.primary;

    // Simulated waveform bar heights
    final waveHeights = [10.0, 16.0, 22.0, 14.0, 26.0, 18.0, 24.0, 12.0, 20.0, 16.0, 24.0, 14.0];

    final progressRatio = _duration.inMilliseconds > 0
        ? (_position.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      width: 230,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              // Play/Pause button
              GestureDetector(
                onTap: _isLoading ? null : _togglePlay,
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: widget.isMe
                        ? Colors.white.withValues(alpha: 0.25)
                        : accentColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: _isLoading
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(color: color, strokeWidth: 2),
                          )
                        : Icon(
                            _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            color: color,
                            size: 24,
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Animated Waveform visualizer
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: List.generate(waveHeights.length, (index) {
                    final barProgress = (index + 1) / waveHeights.length;
                    final isPassed = progressRatio >= barProgress;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 3.5,
                      height: _isPlaying
                          ? (waveHeights[index] * (0.6 + (0.4 * ((index % 3 + 1) / 3))))
                          : waveHeights[index],
                      decoration: BoxDecoration(
                        color: isPassed
                            ? color
                            : color.withValues(alpha: widget.isMe ? 0.35 : 0.2),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    );
                  }),
                ),
              ),

              const SizedBox(width: 8),

              // Speed Pill
              GestureDetector(
                onTap: _togglePlaybackRate,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    color: widget.isMe
                        ? Colors.white.withValues(alpha: 0.2)
                        : (isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.06)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${_playbackRate.toStringAsFixed(1)}x',
                    style: TextStyle(
                      color: color,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),

          // Duration display & mini slider
          SliderTheme(
            data: SliderThemeData(
              trackHeight: 2,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 8),
              activeTrackColor: color,
              inactiveTrackColor: color.withValues(alpha: 0.25),
              thumbColor: color,
            ),
            child: Slider(
              value: _position.inMilliseconds.toDouble(),
              min: 0.0,
              max: _duration.inMilliseconds > 0 ? _duration.inMilliseconds.toDouble() : 100.0,
              onChanged: (value) async {
                final position = Duration(milliseconds: value.toInt());
                await _coordinator.seek(position);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatDuration(_position),
                  style: TextStyle(color: color.withValues(alpha: 0.8), fontSize: 10, fontWeight: FontWeight.w600),
                ),
                Text(
                  _formatDuration(_duration),
                  style: TextStyle(color: color.withValues(alpha: 0.8), fontSize: 10, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
