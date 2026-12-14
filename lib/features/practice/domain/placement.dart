import 'dart:math' as math;
import 'package:guolinguo/features/practice/domain/app_language.dart';

const placementBands = [500, 1000, 2000, 4000, 8000];
const promotionStreak = 8;
const demotionStreak = 5;
const promotionScore = 90;
const demotionScore = 50;

int estimateVocabulary(List<double> proportions,
    {double falsePositiveRate = 0}) {
  var total = 0.0;
  var previous = 0;
  for (var i = 0; i < placementBands.length && i < proportions.length; i++) {
    final corrected = ((proportions[i] - falsePositiveRate) /
            math.max(0.01, 1 - falsePositiveRate))
        .clamp(0.0, 1.0);
    total += (placementBands[i] - previous) * corrected;
    previous = placementBands[i];
  }
  return total.round();
}

int speechScore(String original, String spoken) {
  List<String> words(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ')
      .trim()
      .split(RegExp(r'\s+'))
      .where((x) => x.isNotEmpty)
      .toList();
  final a = words(original), b = words(spoken);
  if (a.isEmpty) return 0;
  var row = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 0; i < a.length; i++) {
    final next = <int>[i + 1];
    for (var j = 0; j < b.length; j++) {
      next.add(math.min(math.min(next[j] + 1, row[j + 1] + 1),
          row[j] + (a[i] == b[j] ? 0 : 1)));
    }
    row = next;
  }
  return (100 * (1 - row.last / a.length)).clamp(0, 100).round();
}

Difficulty placementLevel(int vocabulary, List<int> speech) {
  final vocab = (vocabulary / 8000 * 100).clamp(0.0, 100.0);
  final score = speech.isEmpty
      ? vocab
      : (vocab + speech.reduce((a, b) => a + b) / speech.length) / 2;
  return score >= 70
      ? Difficulty.advanced
      : score >= 40
          ? Difficulty.intermediate
          : Difficulty.beginner;
}

class LevelAdjustment {
  const LevelAdjustment(this.level, this.high, this.low);
  final Difficulty level;
  final int high, low;
  LevelAdjustment add(int score) {
    final h = score >= promotionScore ? high + 1 : 0;
    final l = score < demotionScore ? low + 1 : 0;
    if (h >= promotionStreak && level.index < Difficulty.values.length - 1)
      return LevelAdjustment(Difficulty.values[level.index + 1], 0, 0);
    if (l >= demotionStreak && level.index > 0)
      return LevelAdjustment(Difficulty.values[level.index - 1], 0, 0);
    return LevelAdjustment(level, h, l);
  }
}
