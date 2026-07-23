import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

typedef SpeechResultCallback =
    void Function(String recognizedWords, bool isFinal);

class SpeechService {
  SpeechService({required this.onStatus, required this.onError});

  final void Function(String status) onStatus;
  final void Function(String message) onError;
  final SpeechToText _speech = SpeechToText();
  String? _englishLocaleId;

  bool get isListening => _speech.isListening;

  Future<bool> initialize() async {
    final bool available = await _speech.initialize(
      onStatus: onStatus,
      onError: (SpeechRecognitionError error) => onError(error.errorMsg),
    );
    if (!available) return false;

    final List<LocaleName> locales = await _speech.locales();
    for (final LocaleName locale in locales) {
      final String normalized = locale.localeId.toLowerCase();
      if (normalized == 'en_us' || normalized == 'en-us') {
        _englishLocaleId = locale.localeId;
        return true;
      }
    }
    for (final LocaleName locale in locales) {
      if (locale.localeId.toLowerCase().startsWith('en')) {
        _englishLocaleId = locale.localeId;
        break;
      }
    }
    return true;
  }

  Future<void> listen({
    required SpeechResultCallback onResult,
    required void Function(double level) onSoundLevel,
  }) async {
    await _speech.listen(
      onResult: (SpeechRecognitionResult result) {
        onResult(result.recognizedWords, result.finalResult);
      },
      onSoundLevelChange: onSoundLevel,
      listenOptions: SpeechListenOptions(
        cancelOnError: true,
        partialResults: true,
        listenMode: ListenMode.dictation,
        pauseFor: const Duration(seconds: 3),
        listenFor: const Duration(seconds: 15),
        localeId: _englishLocaleId,
      ),
    );
  }

  Future<void> stop() => _speech.stop();

  Future<void> cancel() => _speech.cancel();
}
