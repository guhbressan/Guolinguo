import 'package:flutter_test/flutter_test.dart';
import 'package:guolinguo/features/practice/domain/lesson.dart';
import 'package:guolinguo/features/practice/domain/practice_preferences.dart';

void main() {
  test('parses an AI-generated dialogue lesson', () {
    final Lesson lesson = Lesson.fromJson(<String, dynamic>{
      'id': 'ai-1',
      'topic': 'Tecnologia',
      'title': 'Tecnologia no trabalho',
      'level': 'Fluência avançada',
      'dialogueMode': 'continuous',
      'generatedByAi': true,
      'exercises': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'tech-1',
          'text': 'Could this tool streamline the workflow?',
          'translation':
              'Esta ferramenta poderia agilizar o fluxo de trabalho?',
          'context': 'Explicando um benefício',
          'focus': 'Conecte as palavras com naturalidade.',
          'expectedDurationMs': 3600,
          'answerText': 'Yes, it can automate the repetitive steps.',
          'answerTranslation':
              'Sim, ela pode automatizar as etapas repetitivas.',
          'answerFocus': 'Mantenha um ritmo natural.',
          'answerExpectedDurationMs': 3900,
        },
      ],
    });

    expect(lesson.topic, 'Tecnologia');
    expect(lesson.dialogueMode, DialogueMode.continuous);
    expect(lesson.generatedByAi, isTrue);
    expect(lesson.repetitionCount, 2);
    expect(lesson.exercises.single.answerText, contains('automate'));
    expect(lesson.exercises.single.answerExpectedDuration.inMilliseconds, 3900);
  });
}
