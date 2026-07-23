import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:guolinguo/features/practice/domain/lesson.dart';

class LessonGenerationException implements Exception {
  const LessonGenerationException(this.message);

  final String message;

  @override
  String toString() => message;
}

class LessonService {
  LessonService({
    String apiBaseUrl = const String.fromEnvironment(
      'GUOLINGUO_API_BASE_URL',
    ),
  }) : _apiBaseUrl = apiBaseUrl.trim().replaceFirst(RegExp(r'/$'), '');

  final String _apiBaseUrl;

  bool get isConfigured => _apiBaseUrl.isNotEmpty;

  String get apiBaseUrl => _apiBaseUrl;

  Future<Lesson> generate({
    required String topic,
    int exerciseCount = 10,
  }) async {
    final String normalizedTopic = topic.trim();
    if (normalizedTopic.length < 3) {
      throw const LessonGenerationException(
        'Escreva um tema com pelo menos 3 caracteres.',
      );
    }
    if (!isConfigured) {
      throw const LessonGenerationException(
        'A geração por IA ainda não está conectada neste APK.',
      );
    }

    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final HttpClientRequest request = await client.postUrl(
        Uri.parse('$_apiBaseUrl/api/lessons'),
      );
      request.headers.contentType = ContentType.json;
      request.write(
        jsonEncode(<String, Object>{
          'topic': normalizedTopic,
          'level': 'advanced',
          'exerciseCount': exerciseCount,
        }),
      );

      final HttpClientResponse response = await request.close().timeout(
        const Duration(seconds: 75),
      );
      final String responseBody = await response
          .transform(utf8.decoder)
          .join();

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw LessonGenerationException(_messageFromError(responseBody));
      }

      final Object? decoded = jsonDecode(responseBody);
      if (decoded is! Map<String, dynamic>) {
        throw const LessonGenerationException(
          'A IA retornou uma prática em formato inválido.',
        );
      }
      return Lesson.fromJson(decoded);
    } on LessonGenerationException {
      rethrow;
    } on SocketException {
      throw const LessonGenerationException(
        'Não foi possível conectar ao servidor da IA. Verifique a internet.',
      );
    } on TimeoutException {
      throw const LessonGenerationException(
        'A IA demorou para responder. Tente novamente.',
      );
    } on FormatException {
      throw const LessonGenerationException(
        'A IA retornou uma prática incompleta. Tente outro tema.',
      );
    } on Object {
      throw const LessonGenerationException(
        'Não foi possível criar a prática agora. Tente novamente.',
      );
    } finally {
      client.close(force: true);
    }
  }

  String _messageFromError(String responseBody) {
    try {
      final Object? decoded = jsonDecode(responseBody);
      if (decoded is Map<String, dynamic>) {
        final Object? message = decoded['error'];
        if (message is String && message.trim().isNotEmpty) {
          return message.trim();
        }
      }
    } on FormatException {
      // Retorna a mensagem genérica abaixo.
    }
    return 'Não foi possível criar a prática com IA.';
  }
}
