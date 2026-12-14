import 'dart:math' as math;

import 'package:guolinguo/features/practice/domain/exercise.dart';
import 'package:guolinguo/features/practice/domain/speech_evaluation.dart';

class SpeechEvaluator {
  const SpeechEvaluator();

  SpeechEvaluation evaluate({
    required Exercise exercise,
    required String recognizedText,
    required Duration spokenDuration,
  }) {
    final List<String> expected = _tokens(exercise.text);
    final List<String> recognized = _tokens(recognizedText);
    final int distance = _levenshtein(expected, recognized);
    final int denominator = math.max(expected.length, recognized.length);
    final double accuracy = denominator == 0
        ? 0
        : (1 - distance / denominator).clamp(0, 1).toDouble();
    final List<String> missingWords = _missingWords(expected, recognized);
    final double completeness = expected.isEmpty
        ? 0
        : ((expected.length - missingWords.length) / expected.length)
            .clamp(0, 1)
            .toDouble();
    final double textScore = (accuracy * 0.7) + (completeness * 0.3);
    final double rhythmScore = _rhythmScore(
      actual: spokenDuration,
      expected: exercise.expectedDuration,
    );
    final int score = ((textScore * 0.82 + rhythmScore * 0.18) * 100).round();
    final EvaluationLevel level = _levelFor(score);

    return SpeechEvaluation(
      score: score,
      textScore: textScore,
      rhythmScore: rhythmScore,
      level: level,
      guidance: _guidance(
        level: level,
        missingWords: missingWords,
        actual: spokenDuration,
        expected: exercise.expectedDuration,
      ),
      missingWords: missingWords,
    );
  }

  List<String> _tokens(String value) {
    return value
        .toLowerCase()
        .replaceAll('’', "'")
        .replaceAll(RegExp("[^a-z0-9']"), ' ')
        .split(RegExp(r'\s+'))
        .where((String token) => token.isNotEmpty)
        .map((String token) => token.replaceAll("'", ''))
        .toList(growable: false);
  }

  List<String> _missingWords(List<String> expected, List<String> recognized) {
    final List<String> remaining = List<String>.of(recognized);
    final List<String> missing = <String>[];

    for (final String word in expected) {
      final int index = remaining.indexOf(word);
      if (index == -1) {
        missing.add(word);
      } else {
        remaining.removeAt(index);
      }
    }
    return missing;
  }

  int _levenshtein(List<String> source, List<String> target) {
    if (source.isEmpty) return target.length;
    if (target.isEmpty) return source.length;

    List<int> previous = List<int>.generate(
      target.length + 1,
      (int index) => index,
    );

    for (int sourceIndex = 0; sourceIndex < source.length; sourceIndex++) {
      final List<int> current = <int>[sourceIndex + 1];
      for (int targetIndex = 0; targetIndex < target.length; targetIndex++) {
        final int insertion = current[targetIndex] + 1;
        final int deletion = previous[targetIndex + 1] + 1;
        final int substitution = previous[targetIndex] +
            (source[sourceIndex] == target[targetIndex] ? 0 : 1);
        current.add(math.min(insertion, math.min(deletion, substitution)));
      }
      previous = current;
    }
    return previous.last;
  }

  double _rhythmScore({required Duration actual, required Duration expected}) {
    if (actual.inMilliseconds <= 0 || expected.inMilliseconds <= 0) return 0;
    final double ratio = actual.inMilliseconds / expected.inMilliseconds;
    final double relativeDifference = (ratio - 1).abs();
    return (1 - relativeDifference / 0.75).clamp(0, 1).toDouble();
  }

  EvaluationLevel _levelFor(int score) {
    if (score >= 92) return EvaluationLevel.excellent;
    if (score >= 82) return EvaluationLevel.veryGood;
    if (score >= 68) return EvaluationLevel.good;
    if (score >= 50) return EvaluationLevel.needsWork;
    return EvaluationLevel.tryAgain;
  }

  String _guidance({
    required EvaluationLevel level,
    required List<String> missingWords,
    required Duration actual,
    required Duration expected,
  }) {
    if (missingWords.isNotEmpty) {
      final String words = missingWords.take(3).join(', ');
      return 'Ouça novamente e tente incluir: $words.';
    }
    if (actual > expected * 1.3) {
      return 'Boa correspondência. Agora conecte mais as palavras e reduza as pausas.';
    }
    if (actual < expected * 0.72) {
      return 'O ritmo ficou rápido. Repita com um pouco mais de clareza.';
    }
    return switch (level) {
      EvaluationLevel.excellent =>
        'Excelente. O texto e o ritmo ficaram muito próximos do modelo.',
      EvaluationLevel.veryGood =>
        'Muito boa. Repita mais uma vez buscando uma entonação mais natural.',
      EvaluationLevel.good =>
        'Boa. Ouça o modelo outra vez e copie melhor o ritmo.',
      EvaluationLevel.needsWork =>
        'Ouça novamente e repita em blocos, sem acelerar.',
      EvaluationLevel.tryAgain =>
        'Tente novamente mais devagar e próximo do microfone.',
    };
  }
}
