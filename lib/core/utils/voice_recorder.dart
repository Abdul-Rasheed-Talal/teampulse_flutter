import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:record/record.dart';
import 'package:uuid/uuid.dart';

import 'file_bytes_reader.dart';

class RecordedVoiceNote {
  const RecordedVoiceNote({
    required this.fileName,
    required this.mimeType,
    required this.bytes,
    required this.durationSeconds,
    this.localPath,
  });

  final String fileName;
  final String mimeType;
  final Uint8List bytes;
  final int durationSeconds;
  final String? localPath;
}

class VoiceNoteRecorder {
  final AudioRecorder _recorder = AudioRecorder();
  static const _uuid = Uuid();

  DateTime? _startedAt;
  String? _activeFileName;
  String? _activeMimeType;
  bool _isRecording = false;

  bool get isRecording => _isRecording;

  Future<bool> start() async {
    final granted = await _recorder.hasPermission();
    if (!granted) return false;

    final id = _uuid.v4().substring(0, 8);
    if (kIsWeb) {
      _activeFileName = 'voice_$id.webm';
      _activeMimeType = 'audio/webm';
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.opus,
          bitRate: 64000,
          sampleRate: 44100,
        ),
        path: '',
      );
    } else {
      _activeFileName = 'voice_$id.m4a';
      _activeMimeType = 'audio/mp4';
      final path = await createTempVoicePath(_activeFileName!);
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 44100,
        ),
        path: path,
      );
    }

    _startedAt = DateTime.now();
    _isRecording = true;
    return true;
  }

  Future<RecordedVoiceNote?> stop() async {
    if (!_isRecording) return null;
    _isRecording = false;

    final elapsed = _startedAt != null
        ? DateTime.now().difference(_startedAt!).inSeconds.clamp(1, 600)
        : 1;
    final path = await _recorder.stop();
    if (path == null || path.isEmpty) return null;

    final bytes = await readRecordedBytes(path);
    if (bytes.isEmpty) return null;

    return RecordedVoiceNote(
      fileName: _activeFileName ?? 'voice_note.m4a',
      mimeType: _activeMimeType ?? 'audio/mp4',
      bytes: bytes,
      durationSeconds: elapsed,
      localPath: kIsWeb ? null : path,
    );
  }

  Future<void> cancel() async {
    if (!_isRecording) return;
    _isRecording = false;
    await _recorder.cancel();
  }

  Future<void> dispose() async {
    if (_isRecording) {
      await _recorder.cancel();
      _isRecording = false;
    }
    await _recorder.dispose();
  }
}
