import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/shared_file.dart';

class VoiceMessageBubble extends StatefulWidget {
  const VoiceMessageBubble({
    super.key,
    required this.file,
    required this.isMe,
    this.durationSeconds,
  });

  final SharedFile file;
  final bool isMe;
  final int? durationSeconds;

  @override
  State<VoiceMessageBubble> createState() => _VoiceMessageBubbleState();
}

class _VoiceMessageBubbleState extends State<VoiceMessageBubble> {
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;

  PlayerState _playerState = PlayerState.stopped;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    if (widget.durationSeconds != null && widget.durationSeconds! > 0) {
      _duration = Duration(seconds: widget.durationSeconds!);
    }
    _stateSub = _player.onPlayerStateChanged.listen((state) {
      if (!mounted) return;
      setState(() {
        _playerState = state;
        if (state == PlayerState.completed) {
          _position = Duration.zero;
        }
      });
    });
    _posSub = _player.onPositionChanged.listen((pos) {
      if (mounted) setState(() => _position = pos);
    });
    _durSub = _player.onDurationChanged.listen((dur) {
      if (mounted && dur.inMilliseconds > 0) {
        setState(() => _duration = dur);
      }
    });
  }

  @override
  void dispose() {
    _stateSub?.cancel();
    _posSub?.cancel();
    _durSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _togglePlay() async {
    if (_playerState == PlayerState.playing) {
      await _player.pause();
      return;
    }

    setState(() => _loading = true);
    try {
      if (_playerState == PlayerState.paused) {
        await _player.resume();
        return;
      }

      Source? source;
      if (widget.file.url != null && widget.file.url!.isNotEmpty) {
        source = UrlSource(widget.file.url!);
      } else if (!kIsWeb &&
          widget.file.localPath != null &&
          widget.file.localPath!.isNotEmpty) {
        source = DeviceFileSource(widget.file.localPath!);
      } else if (widget.file.base64Audio != null &&
          widget.file.base64Audio!.isNotEmpty) {
        final bytes = base64Decode(widget.file.base64Audio!);
        source = BytesSource(bytes, mimeType: widget.file.mimeType);
      }

      if (source == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Audio preview unavailable for this sample clip.'),
            ),
          );
        }
        return;
      }

      await _player.play(source);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to play voice note: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMe = widget.isMe;
    final fg = isMe ? Colors.white : AppColors.ink;
    final muted = isMe ? Colors.white70 : AppColors.inkMuted;
    final accentBg = isMe
        ? Colors.white.withValues(alpha: 0.2)
        : AppColors.primarySoft;
    final accentFg = isMe ? Colors.white : AppColors.primary;

    final totalMs = _duration.inMilliseconds > 0 ? _duration.inMilliseconds : 1;
    final progress = (_position.inMilliseconds / totalMs).clamp(0.0, 1.0);
    final isPlaying = _playerState == PlayerState.playing;

    return Container(
      width: 245,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isMe ? AppColors.primary : AppColors.surface,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: Radius.circular(isMe ? 16 : 4),
          bottomRight: Radius.circular(isMe ? 4 : 16),
        ),
        border: isMe ? null : Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: _loading ? null : _togglePlay,
            customBorder: const CircleBorder(),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: accentBg,
                shape: BoxShape.circle,
              ),
              child: _loading
                  ? Padding(
                      padding: const EdgeInsets.all(11),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: accentFg,
                      ),
                    )
                  : Icon(
                      isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      color: accentFg,
                      size: 24,
                    ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.mic_rounded, size: 13, color: muted),
                    const SizedBox(width: 4),
                    Text(
                      'Voice note',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: fg,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      isPlaying || _position.inSeconds > 0
                          ? '${AppFormatters.duration(_position.inSeconds)} / ${AppFormatters.duration(_duration.inSeconds)}'
                          : AppFormatters.duration(
                              _duration.inSeconds > 0
                                  ? _duration.inSeconds
                                  : (widget.durationSeconds ?? 0),
                            ),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                _WaveformBar(
                  progress: progress,
                  activeColor: accentFg,
                  inactiveColor: isMe
                      ? Colors.white.withValues(alpha: 0.32)
                      : AppColors.border,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WaveformBar extends StatelessWidget {
  const _WaveformBar({
    required this.progress,
    required this.activeColor,
    required this.inactiveColor,
  });

  final double progress;
  final Color activeColor;
  final Color inactiveColor;

  static const _heights = [
    0.35, 0.75, 0.55, 0.95, 0.65, 0.45, 0.85, 1.0, 0.6, 0.4,
    0.8, 0.9, 0.5, 0.7, 0.4, 0.85, 0.6, 0.45, 0.7, 0.35,
  ];

  @override
  Widget build(BuildContext context) {
    final activeCount = (progress * _heights.length).round();
    return SizedBox(
      height: 18,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(_heights.length, (i) {
          final isActive = i < activeCount;
          return Container(
            width: 3,
            height: 18 * _heights[i],
            decoration: BoxDecoration(
              color: isActive ? activeColor : inactiveColor,
              borderRadius: BorderRadius.circular(2),
            ),
          );
        }),
      ),
    );
  }
}
