import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_tts/flutter_tts.dart';

class VoiceService {
  VoiceService({
    String apiBaseUrl = const String.fromEnvironment(
      'GUOLINGUO_API_BASE_URL',
    ),
  }) : _apiBaseUrl = apiBaseUrl.trim().replaceFirst(RegExp(r'/$'), '');

  final FlutterTts _tts = FlutterTts();
  final AudioPlayer _audioPlayer = AudioPlayer();
  final Map<String, Uint8List> _audioCache = <String, Uint8List>{};
  final String _apiBaseUrl;

  bool get hasAiVoice => _apiBaseUrl.isNotEmpty;

  Future<void> initialize() async {
    await _tts.setLanguage('en-US');
    await _tts.setPitch(1);
    await _tts.setVolume(1);
    await _tts.awaitSpeakCompletion(true);
    await _selectBestInstalledVoice();
  }

  Future<void> speak(String text, {required bool slowly}) async {
    await stop();

    if (hasAiVoice) {
      try {
        final Uint8List bytes = await _loadAiSpeech(text, slowly: slowly);
        await _audioPlayer.play(BytesSource(bytes));
        return;
      } on Object {
        // Se o servidor estiver indisponível, a prática continua com a melhor
        // voz instalada no aparelho.
      }
    }

    await _tts.setSpeechRate(slowly ? 0.39 : 0.50);
    await _tts.speak(text);
  }

  Future<void> stop() async {
    await _audioPlayer.stop();
    await _tts.stop();
  }

  Future<void> dispose() async {
    await stop();
    await _audioPlayer.dispose();
  }

  Future<Uint8List> _loadAiSpeech(
    String text, {
    required bool slowly,
  }) async {
    final String cacheKey = '${slowly ? 'slow' : 'normal'}::$text';
    final Uint8List? cached = _audioCache[cacheKey];
    if (cached != null) return cached;

    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final HttpClientRequest request = await client.postUrl(
        Uri.parse('$_apiBaseUrl/api/speech'),
      );
      request.headers.contentType = ContentType.json;
      request.write(
        jsonEncode(<String, String>{
          'text': text,
          'speed': slowly ? 'slow' : 'normal',
        }),
      );

      final HttpClientResponse response = await request.close().timeout(
        const Duration(seconds: 45),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'Falha ao gerar voz por IA (${response.statusCode}).',
        );
      }

      final List<int> chunks = await response.fold<List<int>>(
        <int>[],
        (List<int> bytes, List<int> chunk) => bytes..addAll(chunk),
      );
      final Uint8List audio = Uint8List.fromList(chunks);
      _audioCache[cacheKey] = audio;
      return audio;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _selectBestInstalledVoice() async {
    final Object? rawVoices = await _tts.getVoices;
    if (rawVoices is! List<Object?>) return;

    Map<String, String>? bestVoice;
    int bestScore = -1;
    for (final Object? rawVoice in rawVoices) {
      if (rawVoice is! Map<Object?, Object?>) continue;
      final String name = '${rawVoice['name'] ?? ''}'.trim();
      final String locale = '${rawVoice['locale'] ?? ''}'.trim();
      if (name.isEmpty || locale.isEmpty) continue;

      final String normalizedLocale = locale.toLowerCase().replaceAll('_', '-');
      if (!normalizedLocale.startsWith('en')) continue;

      final String normalizedName = name.toLowerCase();
      int score = normalizedLocale == 'en-us' ? 20 : 10;
      if (normalizedName.contains('natural')) score += 12;
      if (normalizedName.contains('neural')) score += 11;
      if (normalizedName.contains('enhanced')) score += 10;
      if (normalizedName.contains('premium')) score += 9;
      if (normalizedName.contains('google')) score += 4;

      if (score > bestScore) {
        bestScore = score;
        bestVoice = <String, String>{'name': name, 'locale': locale};
      }
    }

    if (bestVoice != null) await _tts.setVoice(bestVoice);
  }
}
