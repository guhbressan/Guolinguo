import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Captures the user's own voice while they practice, alongside speech
/// recognition (which never exposes the raw audio itself). Keeps only the
/// most recent take — no history, no permanent storage — so it can be
/// played back once via [play].
class RecordingService {
  AudioRecorder? _recorder;
  AudioPlayer? _player;
  String? _lastPath;

  AudioRecorder get _rec => _recorder ??= AudioRecorder();
  AudioPlayer get _play => _player ??= AudioPlayer();

  String? get lastPath => _lastPath;

  bool get hasRecording => _lastPath != null;

  /// Starts capturing to a temp file. Returns false (without throwing) if
  /// the microphone permission is unavailable, so callers can proceed with
  /// speech recognition regardless — recording playback is a bonus, not a
  /// requirement.
  Future<bool> start() async {
    try {
      if (!await _rec.hasPermission()) return false;
      final dir = await getTemporaryDirectory();
      final path =
          '${dir.path}/guolinguo_take_${DateTime.now().microsecondsSinceEpoch}.m4a';
      await _rec.start(const RecordConfig(), path: path);
      return true;
    } on Object {
      return false;
    }
  }

  Future<void> stop() async {
    try {
      final path = await _rec.stop();
      await _deleteLast();
      _lastPath = path;
    } on Object {
      // Ignore stop failures; the next start/clear still cleans up.
    }
  }

  Future<void> cancel() async {
    try {
      await _recorder?.cancel();
    } on Object {
      // Cancel is best-effort when the plugin is missing or idle.
    }
  }

  Future<void> play() async {
    final path = _lastPath;
    if (path == null) return;
    await _play.stop();
    await _play.play(DeviceFileSource(path));
  }

  Future<void> clear() async {
    await _deleteLast();
    _lastPath = null;
  }

  Future<void> _deleteLast() async {
    final path = _lastPath;
    if (path == null) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } on Object {
      // Best-effort deletion of the last take.
    }
  }

  /// Deletes practice/placement takes left in the temp directory.
  /// Safe to call when plugins are unavailable (tests, factory reset).
  static Future<void> deleteTemporaryTakes() async {
    try {
      final dir = await getTemporaryDirectory();
      if (!await dir.exists()) return;
      await for (final entity in dir.list()) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.isEmpty
            ? entity.path
            : entity.uri.pathSegments.last;
        if (name.startsWith('guolinguo_take_') && name.endsWith('.m4a')) {
          try {
            await entity.delete();
          } on Object {
            // Skip files that cannot be removed.
          }
        }
      }
    } on Object {
      // No temp directory in tests / desktop without path_provider.
    }
  }

  Future<void> dispose() async {
    try {
      await _player?.dispose();
    } on Object {
      // Plugin may be missing in tests.
    }
    try {
      await _recorder?.dispose();
    } on Object {
      // Plugin may be missing in tests.
    }
    await clear();
  }
}
