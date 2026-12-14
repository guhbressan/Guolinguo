import 'dart:async';

import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

typedef SpeechResultCallback = void Function(
    String recognizedWords, bool isFinal);

class SpeechService {
  SpeechService(
      {required this.localeCode,
      required this.onStatus,
      required this.onError});
  final String localeCode;
  final void Function(String status) onStatus;
  final void Function(String message) onError;
  final SpeechToText _speech = SpeechToText();
  String? _localeId;
  Completer<bool>? _readyCompleter;
  bool get isListening => _speech.isListening;

  Future<bool> initialize() async {
    final available = await _speech.initialize(
        onStatus: _handleStatus,
        onError: (SpeechRecognitionError error) {
          _completeReady(false);
          onError(error.errorMsg);
        });
    if (!available) return false;
    final locales = await _speech.locales();
    final normalizedTarget = localeCode.toLowerCase().replaceAll('-', '_');
    for (final locale in locales) {
      if (locale.localeId.toLowerCase().replaceAll('-', '_') ==
          normalizedTarget) {
        _localeId = locale.localeId;
        return true;
      }
    }
    final language = normalizedTarget.split('_').first;
    for (final locale in locales) {
      if (locale.localeId.toLowerCase().startsWith(language)) {
        _localeId = locale.localeId;
        break;
      }
    }
    return true;
  }

  /// Starts recognition and waits for an actual audio callback before
  /// reporting that the microphone is ready. Some platforms emit the
  /// `listening` status immediately after requesting recognition, before the
  /// audio pipeline is able to receive speech.
  Future<bool> listen(
      {required SpeechResultCallback onResult,
      required void Function(double level) onSoundLevel}) async {
    Future<bool> attempt({required bool onDevice}) async {
      final ready = Completer<bool>();
      _readyCompleter = ready;
      try {
        await _speech.listen(
          onResult: (SpeechRecognitionResult result) {
            _completeReady(true);
            onResult(result.recognizedWords, result.finalResult);
          },
          onSoundLevelChange: (level) {
            _completeReady(true);
            onSoundLevel(level);
          },
          listenOptions: SpeechListenOptions(
              cancelOnError: true,
              partialResults: true,
              listenMode: ListenMode.dictation,
              pauseFor: const Duration(seconds: 3),
              listenFor: const Duration(seconds: 20),
              localeId: _localeId,
              onDevice: onDevice),
        );
      } on Object {
        _completeReady(false);
      }

      if (!_speech.isListening) _completeReady(false);
      final confirmed = await ready.future.timeout(const Duration(seconds: 2),
          onTimeout: () => _speech.isListening);
      if (identical(_readyCompleter, ready)) _readyCompleter = null;
      return confirmed && _speech.isListening;
    }

    // Prefer on-device recognition so audio stays on the phone when the
    // platform supports it. If that fails (common when the offline model
    // is missing), fall back to the system recognizer.
    if (await attempt(onDevice: true)) return true;
    try {
      await _speech.cancel();
    } on Object {
      // Best-effort cancel before falling back to network recognition.
    }
    return attempt(onDevice: false);
  }

  void _handleStatus(String status) {
    final normalized = status.toLowerCase();
    if (normalized == 'done' || normalized == 'notlistening') {
      _completeReady(false);
    }
    onStatus(status);
  }

  void _completeReady(bool value) {
    final completer = _readyCompleter;
    if (completer != null && !completer.isCompleted) completer.complete(value);
  }

  Future<void> stop() {
    _completeReady(false);
    return _speech.stop();
  }

  Future<void> cancel() {
    _completeReady(false);
    return _speech.cancel();
  }
}
