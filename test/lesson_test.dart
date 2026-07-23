import 'package:flutter_test/flutter_test.dart';
import 'package:guolinguo/features/practice/domain/lesson.dart';

void main() {
  test('parses an AI-generated lesson', () {
    final Lesson lesson = Lesson.fromJson(<String, dynamic>{
      'id': 'ai-1',
      'topic': 'Tecnologia',
      'title': 'Tecnologia no trabalho',
      'level': 'Fluência avançada',
      'generatedByAi': true,
      'exercises': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'tech-1',
          'text': 'This tool can streamline the entire workflow.',
          'translation':
              'Esta ferramenta pode agilizar todo o fluxo de trabalho.',
          'phonetic': '/ðɪs tul kən ˈstrimˌlaɪn ði ɪnˈtaɪər ˈwɜrkˌfloʊ/',
          'context': 'Explicando um benefício',
          'focus': 'Conecte “streamline the entire”.',
          'expectedDurationMs': 3600,
        },
      ],
    });

    expect(lesson.topic, 'Tecnologia');
    expect(lesson.generatedByAi, isTrue);
    expect(lesson.exercises.single.expectedDuration.inMilliseconds, 3600);
  });
}
