import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:guolinguo/features/practice/domain/lesson.dart';
import 'package:guolinguo/features/practice/domain/practice_preferences.dart';

class LessonGenerationException implements Exception {
  const LessonGenerationException(this.message);
  final String message;
  @override
  String toString() => message;
}

class LessonService {
  static const String _baseUrl = 'https://api.groq.com/openai/v1';
  static const String _model = 'openai/gpt-oss-120b';

  Future<bool> testApiKey(String apiKey) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(Uri.parse('$_baseUrl/models'));
      request.headers
          .set(HttpHeaders.authorizationHeader, 'Bearer ${apiKey.trim()}');
      final response =
          await request.close().timeout(const Duration(seconds: 25));
      await response.drain<void>();
      return response.statusCode >= 200 && response.statusCode < 300;
    } on Object {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  /// Questions carried into the prompt so a regeneration doesn't hand back
  /// what was just practiced. Capped to keep the prompt bounded.
  static const int _maxAvoided = 40;

  Future<Lesson> generate({
    required String topic,
    required String apiKey,
    required PracticePreferences preferences,
    List<String> avoid = const <String>[],
  }) async {
    final normalizedTopic = topic.trim();
    if (normalizedTopic.length < 3)
      throw const LessonGenerationException(
          'Descreva o contexto com pelo menos 3 caracteres.');
    if (apiKey.trim().isEmpty)
      throw const LessonGenerationException(
          'Configure sua chave Groq nas configurações.');

    final dialogues = <Map<String, dynamic>>[];
    final batchCount = (preferences.dialogueCount / 5).ceil();
    Map<String, dynamic>? lessonInfo;
    for (var batchIndex = 0; batchIndex < batchCount; batchIndex++) {
      final count = (preferences.dialogueCount - dialogues.length).clamp(0, 5);
      final batch = await _generateBatch(
        topic: normalizedTopic,
        apiKey: apiKey,
        preferences: preferences,
        count: count,
        batchIndex: batchIndex,
        batchCount: batchCount,
        previous: dialogues,
        avoid: avoid,
      );
      lessonInfo ??= batch;
      final raw = batch['exercises'];
      if (raw is List) {
        for (final item in raw) {
          if (item is Map<String, dynamic> && _valid(item))
            dialogues.add(_clean(item));
        }
      }
    }
    final unique = <String, Map<String, dynamic>>{};
    for (final item in dialogues) {
      unique[item['text'].toString().toLowerCase()] = item;
    }
    if (unique.length < preferences.dialogueCount) {
      throw const LessonGenerationException(
          'A IA não retornou diálogos válidos suficientes. Tente novamente.');
    }
    final exercises = unique.values.take(preferences.dialogueCount).toList();
    final payload = <String, dynamic>{
      'id':
          '${lessonInfo?['id'] ?? 'groq-lesson'}-${preferences.dialogueCount}',
      'title': lessonInfo?['title'] ?? normalizedTopic,
      'level': lessonInfo?['level'] ?? preferences.difficulty.apiValue,
      'topic': normalizedTopic,
      'dialogueMode': preferences.dialogueMode.apiValue,
      'generatedByAi': true,
      'exercises': <Map<String, dynamic>>[
        for (var index = 0; index < exercises.length; index++)
          <String, dynamic>{
            ...exercises[index],
            'id': 'dialogue-${(index + 1).toString().padLeft(3, '0')}'
          }
      ],
    };
    return Lesson.fromJson(payload);
  }

  Future<Map<String, dynamic>> _generateBatch({
    required String topic,
    required String apiKey,
    required PracticePreferences preferences,
    required int count,
    required int batchIndex,
    required int batchCount,
    required List<Map<String, dynamic>> previous,
    required List<String> avoid,
  }) async {
    final study = preferences.studyLanguage.nativeName;
    final native = preferences.appLanguage.nativeName;
    final range =
        '${preferences.sentenceSize.minimumWords}-${preferences.sentenceSize.maximumWords}';
    final continuous = preferences.dialogueMode == DialogueMode.continuous;
    final prior = continuous && previous.isNotEmpty
        ? previous
            .takeLast(10)
            .map((item) => 'Q: ${item['text']}\nA: ${item['answerText']}')
            .join('\n')
        : '';
    final system =
        'You create guided speaking practice. Return exactly $count dialogue pairs. '
        'The studied language is $study and translations/instructions are in $native. '
        'Each pair contains one natural question and one direct suggested answer. '
        'Question and answer must each contain $range words. Difficulty: ${preferences.difficulty.apiValue}. '
        '${continuous ? 'All pairs form one continuous conversation and each answer prepares the next turn.' : 'Each pair is an independent situation within the same topic.'} '
        'Do not prefix text with Q:, A:, Question:, Answer:, Pergunta: or Resposta:. '
        'Questions end with the correct question punctuation for $study. Answers are statements, not questions. '
        'Use native, fluent spoken $study and faithful $native translations.';
    // Everything already practiced in this run, plus what earlier batches just
    // produced, so a regeneration never hands back the same questions.
    final alreadyUsed = <String>{
      ...avoid,
      ...previous.map((item) => '${item['text']}')
    }.where((text) => text.trim().isNotEmpty).toList();
    final banned = alreadyUsed.isEmpty
        ? ''
        : '\nThe learner already practiced the questions below. Create entirely '
            'different ones — no repeats and no close paraphrases:\n'
            '${alreadyUsed.takeLast(_maxAvoided).map((text) => '- $text').join('\n')}';
    final user =
        'Topic supplied by the user: "$topic". Batch ${batchIndex + 1} of $batchCount.'
        '${prior.isEmpty ? '' : '\nContinue after these previous turns:\n$prior'}'
        '$banned';
    final body = <String, dynamic>{
      'model': _model,
      'messages': [
        <String, String>{'role': 'system', 'content': system},
        <String, String>{'role': 'user', 'content': user}
      ],
      'reasoning_effort': 'low',
      'response_format': <String, dynamic>{
        'type': 'json_schema',
        'json_schema': <String, dynamic>{
          'name': 'guolinguo_dialogues',
          'strict': true,
          'schema': _schema(count)
        }
      }
    };
    final response = await _postWithRetry(apiKey, body);
    final decoded = jsonDecode(response);
    if (decoded is! Map<String, dynamic>)
      throw const LessonGenerationException('Resposta inválida da Groq.');
    final content = decoded['choices']?[0]?['message']?['content'];
    if (content is! String)
      throw const LessonGenerationException('A Groq não retornou os diálogos.');
    final lesson = jsonDecode(content);
    if (lesson is! Map<String, dynamic>)
      throw const LessonGenerationException(
          'A Groq retornou um formato inválido.');
    return lesson;
  }

  Future<String> _postWithRetry(
      String apiKey, Map<String, dynamic> body) async {
    for (var attempt = 1; attempt <= 6; attempt++) {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 20);
      try {
        final request =
            await client.postUrl(Uri.parse('$_baseUrl/chat/completions'));
        request.headers.contentType = ContentType.json;
        request.headers
            .set(HttpHeaders.authorizationHeader, 'Bearer ${apiKey.trim()}');
        request.write(jsonEncode(body));
        final response =
            await request.close().timeout(const Duration(minutes: 2));
        final text = await response.transform(utf8.decoder).join();
        if (response.statusCode >= 200 && response.statusCode < 300)
          return text;
        final retryable = response.statusCode == 429 ||
            (response.statusCode == 400 &&
                (text.contains('failed_generation') ||
                    text.toLowerCase().contains('failed to generate json')));
        if (retryable && attempt < 6) {
          final retryAfter =
              double.tryParse(response.headers.value('retry-after') ?? '');
          await Future<void>.delayed(Duration(
              milliseconds: retryAfter == null
                  ? 750 * attempt
                  : (retryAfter * 1000).ceil() + 250));
          continue;
        }
        throw LessonGenerationException(_groqError(text, response.statusCode));
      } on LessonGenerationException {
        rethrow;
      } on SocketException {
        throw const LessonGenerationException('Sem conexão com a internet.');
      } on TimeoutException {
        throw const LessonGenerationException(
            'A Groq demorou para responder. Tente novamente.');
      } finally {
        client.close(force: true);
      }
    }
    throw const LessonGenerationException(
        'Limite temporário da Groq atingido.');
  }

  String _groqError(String text, int status) {
    try {
      final data = jsonDecode(text);
      final message = data['error']?['message'];
      if (message is String && message.isNotEmpty)
        return 'A Groq recusou a solicitação: $message';
    } on Object {}
    if (status == 401)
      return 'Chave Groq inválida. Verifique nas configurações.';
    return 'A Groq não respondeu corretamente (erro $status).';
  }

  Map<String, dynamic> _schema(int count) => <String, dynamic>{
        'type': 'object',
        'additionalProperties': false,
        'required': ['id', 'title', 'level', 'exercises'],
        'properties': <String, dynamic>{
          'id': {'type': 'string'},
          'title': {'type': 'string'},
          'level': {'type': 'string'},
          'exercises': <String, dynamic>{
            'type': 'array',
            'minItems': count,
            'maxItems': count,
            'items': <String, dynamic>{
              'type': 'object',
              'additionalProperties': false,
              'required': [
                'id',
                'text',
                'translation',
                'context',
                'focus',
                'expectedDurationMs',
                'answerText',
                'answerTranslation',
                'answerFocus',
                'answerExpectedDurationMs'
              ],
              'properties': <String, dynamic>{
                'id': {'type': 'string'},
                'text': {'type': 'string'},
                'translation': {'type': 'string'},
                'context': {'type': 'string'},
                'focus': {'type': 'string'},
                'expectedDurationMs': {
                  'type': 'integer',
                  'minimum': 1500,
                  'maximum': 15000
                },
                'answerText': {'type': 'string'},
                'answerTranslation': {'type': 'string'},
                'answerFocus': {'type': 'string'},
                'answerExpectedDurationMs': {
                  'type': 'integer',
                  'minimum': 1500,
                  'maximum': 15000
                }
              }
            }
          }
        }
      };

  bool _valid(Map<String, dynamic> item) => [
        'text',
        'translation',
        'context',
        'focus',
        'answerText',
        'answerTranslation',
        'answerFocus'
      ].every((key) =>
          item[key] is String && (item[key] as String).trim().isNotEmpty);
  Map<String, dynamic> _clean(Map<String, dynamic> item) {
    String strip(Object? value) => '${value ?? ''}'
        .replaceFirst(
            RegExp(r'^\s*(?:Q|A|Question|Answer|Pergunta|Resposta)\s*:\s*',
                caseSensitive: false),
            '')
        .trim();
    return <String, dynamic>{
      ...item,
      'text': strip(item['text']),
      'translation': strip(item['translation']),
      'answerText': strip(item['answerText']),
      'answerTranslation': strip(item['answerTranslation'])
    };
  }
}

extension _TakeLast<T> on List<T> {
  Iterable<T> takeLast(int count) => skip(length > count ? length - count : 0);
}
