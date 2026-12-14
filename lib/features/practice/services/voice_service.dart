import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:guolinguo/features/practice/domain/app_language.dart';
import 'package:guolinguo/features/practice/domain/playback_rate.dart';
import 'package:guolinguo/features/practice/domain/practice_preferences.dart';

class VoiceChoice {
  const VoiceChoice(
      {required this.name,
      required this.locale,
      required this.provider,
      this.label});
  final String name;
  final String locale;
  final VoiceProvider provider;
  final String? label;
  String get displayLabel => label ?? name;
}

/// Called with the index of the word currently being spoken (into the
/// whitespace-split word list of the spoken text), or `-1` when playback
/// finishes and no word should remain highlighted.
typedef WordBoundaryCallback = void Function(int wordIndex);

/// Thrown when the device engine refused every attempt to speak, so the
/// screen can report it instead of staying silent.
class VoicePlaybackException implements Exception {
  const VoicePlaybackException();
  @override
  String toString() => 'A voz do aparelho não respondeu.';
}

class VoiceService {
  VoiceService({required this.preferences, required this.apiKey});
  final PracticePreferences preferences;
  final String? apiKey;
  final FlutterTts _tts = FlutterTts();
  AudioPlayer? _audioPlayerInstance;
  AudioPlayer get _audioPlayer => _audioPlayerInstance ??= AudioPlayer();
  final Map<String, Uint8List> _audioCache = {};

  WordBoundaryCallback? _deviceWordBoundary;
  List<int> _deviceWordStarts = const [];
  StreamSubscription<void>? _completionSub;
  List<Timer> _wordTimers = const [];
  Completer<void>? _playCompleter;
  bool _stopRequested = false;

  static const double _deviceBaseRate = 0.5;
  static const int _groqMaxChars = 200;
  static const Duration _wordPause = Duration(milliseconds: 320);

  bool get _hasApiKey => apiKey?.trim().isNotEmpty == true;

  bool get _studyLanguageSupportsGroq =>
      preferences.studyLanguage == AppLanguage.english ||
      preferences.studyLanguage == AppLanguage.arabic;

  /// Automatic (no specific voice) uses Groq Orpheus for English and Arabic
  /// when a key is present. An explicitly chosen Groq voice does too.
  bool get _shouldTryGroq {
    if (!_hasApiKey || !_studyLanguageSupportsGroq) return false;
    if (preferences.voiceProvider == VoiceProvider.groq) return true;
    return preferences.voiceName == null || preferences.voiceName!.isEmpty;
  }

  Future<void> initialize() async {
    try {
      await _tts.setSharedInstance(true);
    } on Object {}
    await _tts.setLanguage(preferences.studyLanguage.localeId);
    await _tts.setPitch(1);
    await _tts.setVolume(1);
    await _tts.awaitSpeakCompletion(true);
    _tts.setProgressHandler(_onDeviceProgress);
    if (preferences.voiceProvider == VoiceProvider.device &&
        preferences.voiceName != null) {
      await _tts.setVoice({
        'name': preferences.voiceName!,
        'locale': preferences.voiceLocale ?? preferences.studyLanguage.localeId
      });
    } else {
      await _selectBestInstalledVoice();
    }
  }

  Future<List<VoiceChoice>> availableVoices() async {
    final result = <VoiceChoice>[];
    final raw = await _tts.getVoices;
    if (raw is List) {
      for (final item in raw) {
        if (item is! Map) continue;
        final name = '${item['name'] ?? ''}'.trim();
        final locale = '${item['locale'] ?? ''}'.trim();
        if (name.isEmpty ||
            locale.isEmpty ||
            !locale
                .toLowerCase()
                .replaceAll('_', '-')
                .startsWith(preferences.studyLanguage.code)) continue;
        result.add(VoiceChoice(
            name: name,
            locale: locale,
            provider: VoiceProvider.device,
            label: _friendlyVoice(name, locale)));
      }
    }
    if (preferences.studyLanguage == AppLanguage.english) {
      for (final name in [
        'autumn',
        'diana',
        'hannah',
        'austin',
        'daniel',
        'troy'
      ]) {
        result.add(VoiceChoice(
            name: name,
            locale: 'en-US',
            provider: VoiceProvider.groq,
            label: 'Groq • ${_capitalize(name)}'));
      }
    }
    if (preferences.studyLanguage == AppLanguage.arabic) {
      for (final name in [
        'abdullah',
        'fahad',
        'sultan',
        'lulwa',
        'noura',
        'aisha'
      ]) {
        result.add(VoiceChoice(
            name: name,
            locale: 'ar-SA',
            provider: VoiceProvider.groq,
            label: 'Groq • ${_capitalize(name)}'));
      }
    }
    return result;
  }

  /// Speaks [text]. If [onWordBoundary] is given, it is called with the
  /// index of each word as it is spoken, and finally with `-1` once
  /// playback ends. Groq requests are split into chunks of at most 200
  /// characters; failures fall back to the device voice.
  Future<void> speak(String text,
      {required PlaybackRate rate,
      WordBoundaryCallback? onWordBoundary}) async {
    if (rate == PlaybackRate.wordByWord) {
      return speakWordByWord(text, onWordBoundary: onWordBoundary);
    }
    await stop();
    _stopRequested = false;
    final words = _splitWords(text);
    try {
      if (rate == PlaybackRate.slow) {
        var offset = 0;
        final chunks = splitForSlow(text);
        for (var i = 0; i < chunks.length; i++) {
          if (_stopRequested) return;
          final chunk = chunks[i];
          final chunkWords = _splitWords(chunk);
          void boundary(int index) {
            if (index >= 0) onWordBoundary?.call(offset + index);
          }

          var spoken = false;
          if (_shouldTryGroq) {
            try {
              await _speakGroq(chunk, rate, boundary);
              spoken = true;
            } on Object {}
          }
          if (!spoken && !_stopRequested) {
            await _speakDevice(chunk, rate, chunkWords, boundary);
          }
          offset += chunkWords.length;
          if (i < chunks.length - 1 && !_stopRequested) {
            await Future<void>.delayed(const Duration(milliseconds: 200));
          }
        }
        return;
      }
      if (_shouldTryGroq) {
        try {
          await _speakGroq(text, rate, onWordBoundary);
          return;
        } on Object {}
      }
      await _speakDevice(text, rate, words, onWordBoundary);
    } finally {
      onWordBoundary?.call(-1);
    }
  }

  /// Repeats [text] more slowly, one word at a time, with a short pause
  /// between words so the learner can follow along.
  Future<void> speakWordByWord(String text,
      {WordBoundaryCallback? onWordBoundary}) async {
    await stop();
    _stopRequested = false;
    final words = _splitWords(text);
    try {
      for (var i = 0; i < words.length; i++) {
        if (_stopRequested) return;
        onWordBoundary?.call(i);
        final word = words[i];
        var spoken = false;
        if (_shouldTryGroq) {
          try {
            final bytes = await _loadGroqSpeech(word, rate: PlaybackRate.slow);
            if (_stopRequested) return;
            await _playGroqBytes(bytes, [word], null);
            spoken = true;
          } on Object {}
        }
        if (!spoken) {
          await _speakDevice(word, PlaybackRate.slow, [word], null);
        }
        if (_stopRequested) return;
        if (i < words.length - 1) {
          await Future<void>.delayed(_wordPause);
        }
      }
    } finally {
      onWordBoundary?.call(-1);
    }
  }

  Future<void> stop() async {
    _stopRequested = true;
    for (final timer in _wordTimers) {
      timer.cancel();
    }
    _wordTimers = const [];
    final completer = _playCompleter;
    if (completer != null && !completer.isCompleted) completer.complete();
    await _completionSub?.cancel();
    _completionSub = null;
    _deviceWordBoundary = null;
    try {
      await _audioPlayerInstance?.stop();
    } on Object {
      // Plugin may be missing in tests.
    }
    try {
      await _tts.stop();
    } on Object {
      // TTS plugin may be missing in tests.
    }
  }

  Future<void> dispose() async {
    await stop();
    try {
      await _audioPlayerInstance?.dispose();
    } on Object {
      // Plugin may be missing in tests.
    }
  }

  /// The Android plugin silently discards a `speak` request — answering `0`
  /// instead of speaking — whenever it still believes a previous utterance is
  /// playing, and its `stop` handler never clears that belief. The result is
  /// a run of dead taps until some engine event unsticks it. So the answer is
  /// checked here and the request retried, rather than assumed to have worked.
  static const int _maxSpeakAttempts = 3;

  Future<void> _speakGroq(String text, PlaybackRate rate,
      WordBoundaryCallback? onWordBoundary) async {
    final chunks = splitForGroq(text);
    var wordOffset = 0;
    for (final chunk in chunks) {
      if (_stopRequested) return;
      final chunkWords = _splitWords(chunk);
      final bytes = await _loadGroqSpeech(chunk, rate: rate);
      if (_stopRequested) return;
      await _playGroqBytes(
          bytes,
          chunkWords,
          onWordBoundary == null
              ? null
              : (index) {
                  if (index < 0) return;
                  onWordBoundary(wordOffset + index);
                });
      wordOffset += chunkWords.length;
    }
  }

  Future<void> _speakDevice(String text, PlaybackRate rate, List<String> words,
      WordBoundaryCallback? onWordBoundary) async {
    _deviceWordBoundary = onWordBoundary;
    _deviceWordStarts =
        onWordBoundary == null ? const [] : _wordStartOffsets(text);
    await _tts.setSpeechRate(_deviceBaseRate * rate.multiplier);
    try {
      for (var attempt = 0; attempt < _maxSpeakAttempts; attempt++) {
        if (onWordBoundary != null && words.isNotEmpty) onWordBoundary(0);
        final answer = await _tts.speak(text);
        // A stop we asked for also answers 0; that is not a failure to retry.
        if (answer != 0 || _stopRequested) return;
        await _tts.stop();
        await Future<void>.delayed(Duration(milliseconds: 200 * (attempt + 1)));
        if (_stopRequested) return;
      }
      throw const VoicePlaybackException();
    } finally {
      _deviceWordBoundary = null;
    }
  }

  void _onDeviceProgress(String text, int start, int end, String word) {
    final callback = _deviceWordBoundary;
    if (callback == null) return;
    final starts = _deviceWordStarts;
    var index = 0;
    for (var i = 0; i < starts.length; i++) {
      if (starts[i] <= start) {
        index = i;
      } else {
        break;
      }
    }
    callback(index);
  }

  Future<void> _playGroqBytes(Uint8List bytes, List<String> words,
      WordBoundaryCallback? onWordBoundary) async {
    await _audioPlayer.setSourceBytes(bytes);
    var duration = await _audioPlayer.getDuration();
    duration ??= Duration(
        milliseconds:
            220 * words.fold<int>(0, (sum, word) => sum + word.length + 1));

    final completer = Completer<void>();
    _playCompleter = completer;
    _completionSub = _audioPlayer.onPlayerComplete.listen((_) {
      if (!completer.isCompleted) completer.complete();
    });

    final timers = <Timer>[];
    if (onWordBoundary != null && words.isNotEmpty) {
      onWordBoundary(0);
      final totalChars = words
          .fold<int>(0, (sum, word) => sum + word.length)
          .clamp(1, 1 << 30);
      var elapsed = Duration.zero;
      for (var i = 0; i < words.length - 1; i++) {
        elapsed += duration * (words[i].length / totalChars);
        final index = i + 1;
        timers.add(Timer(elapsed, () => onWordBoundary(index)));
      }
    }
    _wordTimers = timers;

    await _audioPlayer.resume();
    await completer.future;
    for (final timer in timers) {
      timer.cancel();
    }
    _wordTimers = const [];
  }

  List<String> _splitWords(String text) =>
      text.split(RegExp(r'\s+')).where((word) => word.isNotEmpty).toList();

  List<int> _wordStartOffsets(String text) =>
      [for (final match in RegExp(r'\S+').allMatches(text)) match.start];

  /// Groups up to four words, ending early at punctuation.
  static List<String> splitForSlow(String text) {
    final words = text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final chunks = <String>[];
    final group = <String>[];
    for (final word in words) {
      group.add(word);
      if (group.length >= 4 || RegExp(r'[,;:.!?，。！？；：]').hasMatch(word)) {
        chunks.add(group.join(' '));
        group.clear();
      }
    }
    if (group.isNotEmpty) chunks.add(group.join(' '));
    return chunks;
  }

  static List<String> splitForGroq(String text,
      {int maxChars = _groqMaxChars}) {
    final value = text.trim();
    if (value.length <= maxChars) return [value];
    final chunks = <String>[];
    final sentences = value.split(RegExp(r'(?<=[.!?。！？؟])\s+'));
    final buffer = StringBuffer();

    void flush() {
      final current = buffer.toString().trim();
      if (current.isNotEmpty) chunks.add(current);
      buffer.clear();
    }

    void appendPart(String part) {
      if (part.length <= maxChars) {
        if (buffer.isNotEmpty && buffer.length + 1 + part.length > maxChars) {
          flush();
        }
        if (buffer.isNotEmpty) buffer.write(' ');
        buffer.write(part);
        return;
      }
      flush();
      final words = part.split(RegExp(r'\s+'));
      for (final word in words) {
        if (word.length > maxChars) {
          flush();
          for (var i = 0; i < word.length; i += maxChars) {
            chunks.add(word.substring(i, math.min(i + maxChars, word.length)));
          }
        } else if (buffer.isNotEmpty &&
            buffer.length + 1 + word.length > maxChars) {
          flush();
          buffer.write(word);
        } else {
          if (buffer.isNotEmpty) buffer.write(' ');
          buffer.write(word);
        }
      }
    }

    for (final sentence in sentences) {
      appendPart(sentence);
    }
    flush();
    return chunks;
  }

  Future<Uint8List> _loadGroqSpeech(String text,
      {required PlaybackRate rate}) async {
    final voice = preferences.voiceName?.isNotEmpty == true
        ? preferences.voiceName!
        : (preferences.studyLanguage == AppLanguage.arabic
            ? 'noura'
            : 'hannah');
    final model = preferences.studyLanguage == AppLanguage.arabic
        ? 'canopylabs/orpheus-arabic-saudi'
        : 'canopylabs/orpheus-v1-english';
    final cacheKey = '$model::$voice::${rate.name}::$text';
    if (_audioCache[cacheKey] case final cached?) return cached;
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client
          .postUrl(Uri.parse('https://api.groq.com/openai/v1/audio/speech'));
      request.headers.contentType = ContentType.json;
      request.headers
          .set(HttpHeaders.authorizationHeader, 'Bearer ${apiKey!.trim()}');
      request.write(jsonEncode({
        'model': model,
        'voice': voice,
        'input': text,
        'response_format': 'wav',
        'speed': rate.multiplier
      }));
      final response =
          await request.close().timeout(const Duration(seconds: 45));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('Groq TTS ${response.statusCode}');
      }
      final chunks = await response
          .fold<List<int>>(<int>[], (bytes, chunk) => bytes..addAll(chunk));
      final audio = Uint8List.fromList(chunks);
      _audioCache[cacheKey] = audio;
      return audio;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _selectBestInstalledVoice() async {
    final voices = await availableVoices();
    final device = voices
        .where((voice) => voice.provider == VoiceProvider.device)
        .toList();
    if (device.isEmpty) return;
    device.sort((a, b) => _score(b).compareTo(_score(a)));
    await _tts
        .setVoice({'name': device.first.name, 'locale': device.first.locale});
    await _tts.setLanguage(device.first.locale);
  }

  int _score(VoiceChoice voice) {
    final name = voice.name.toLowerCase();
    final locale = voice.locale.toLowerCase().replaceAll('_', '-');
    final wanted = preferences.studyLanguage.localeId.toLowerCase();
    var score = 0;
    if (locale == wanted) {
      score += 30;
    } else if (locale.startsWith(preferences.studyLanguage.code)) {
      score += 16;
    }
    if (name.contains('network')) score += 20;
    if (name.contains('neural')) score += 18;
    if (name.contains('wavenet') ||
        name.contains('neural2') ||
        name.contains('chirp')) {
      score += 16;
    }
    if (name.contains('enhanced') ||
        name.contains('premium') ||
        name.contains('natural')) {
      score += 14;
    }
    if (name.contains('google')) score += 6;
    if (name.contains('compact') || name.contains('local')) score -= 6;
    return score;
  }

  String _friendlyVoice(String name, String locale) =>
      '${locale.replaceAll('_', '-')} • ${name.split('-').last}';
  String _capitalize(String value) =>
      '${value[0].toUpperCase()}${value.substring(1)}';
}
