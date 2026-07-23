import 'package:flutter_tts/flutter_tts.dart';

class VoiceService {
  final FlutterTts _tts = FlutterTts();

  Future<void> initialize() async {
    await _tts.setLanguage('en-US');
    await _tts.setPitch(1);
    await _tts.setVolume(1);
    await _tts.awaitSpeakCompletion(true);
  }

  Future<void> speak(String text, {required bool slowly}) async {
    await _tts.stop();
    await _tts.setSpeechRate(slowly ? 0.34 : 0.48);
    await _tts.speak(text);
  }

  Future<void> stop() => _tts.stop();
}
