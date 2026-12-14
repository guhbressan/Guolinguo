import 'package:flutter_test/flutter_test.dart';
import 'package:guolinguo/features/practice/data/hostel_lesson.dart';
import 'package:guolinguo/features/practice/domain/speech_evaluation.dart';
import 'package:guolinguo/features/practice/services/speech_evaluator.dart';

void main() {
  const SpeechEvaluator evaluator = SpeechEvaluator();

  test('classifies an exact and well-timed repetition as excellent', () {
    final SpeechEvaluation result = evaluator.evaluate(
      exercise: hostelFluencyLesson.first,
      recognizedText: hostelFluencyLesson.first.text,
      spokenDuration: hostelFluencyLesson.first.expectedDuration,
    );

    expect(result.score, 100);
    expect(result.level, EvaluationLevel.excellent);
    expect(result.missingWords, isEmpty);
  });

  test('identifies omitted words and recommends review', () {
    final SpeechEvaluation result = evaluator.evaluate(
      exercise: hostelFluencyLesson.first,
      recognizedText: 'What brings you to the world',
      spokenDuration: const Duration(seconds: 5),
    );

    expect(result.score, lessThan(82));
    expect(result.missingWords, isNotEmpty);
    expect(result.shouldReview, isTrue);
  });

  test('penalizes a large rhythm difference', () {
    final SpeechEvaluation result = evaluator.evaluate(
      exercise: hostelFluencyLesson.first,
      recognizedText: hostelFluencyLesson.first.text,
      spokenDuration: const Duration(seconds: 10),
    );

    expect(result.rhythmScore, lessThan(0.5));
    expect(result.score, lessThan(100));
  });
}
