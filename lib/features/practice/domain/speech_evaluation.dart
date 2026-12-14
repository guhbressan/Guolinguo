enum EvaluationLevel { excellent, veryGood, good, needsWork, tryAgain }

class SpeechEvaluation {
  const SpeechEvaluation({
    required this.score,
    required this.textScore,
    required this.rhythmScore,
    required this.level,
    required this.guidance,
    required this.missingWords,
  });

  final int score;
  final double textScore;
  final double rhythmScore;
  final EvaluationLevel level;
  final String guidance;
  final List<String> missingWords;

  String get label => switch (level) {
        EvaluationLevel.excellent => 'Excelente',
        EvaluationLevel.veryGood => 'Muito boa',
        EvaluationLevel.good => 'Boa',
        EvaluationLevel.needsWork => 'Pode melhorar',
        EvaluationLevel.tryAgain => 'Tente novamente',
      };

  bool get shouldReview => score < 82;
}
