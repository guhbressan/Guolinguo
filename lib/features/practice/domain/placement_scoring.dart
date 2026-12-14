import 'dart:math' as math;

import 'package:guolinguo/features/practice/domain/app_language.dart';

/// Approximation from equally sampled, consecutive 500/500/1000/2000/4000
/// frequency bands. Pseudoword selection discounts each observed proportion.
abstract final class PlacementScoring {
  static const bandSizes = <int>[500, 500, 1000, 2000, 4000];

  static int vocabularySize(List<double> knownFractions,
      {double falsePositiveRate = 0}) {
    if (knownFractions.length != bandSizes.length) {
      throw ArgumentError('One fraction is required for each frequency band');
    }
    final falseRate = falsePositiveRate.clamp(0.0, 1.0);
    if (falseRate == 1) return 0;
    var total = 0.0;
    for (var i = 0; i < bandSizes.length; i++) {
      final corrected =
          ((knownFractions[i].clamp(0.0, 1.0) - falseRate) / (1 - falseRate))
              .clamp(0.0, 1.0);
      total += bandSizes[i] * corrected;
    }
    return total.round();
  }

  /// Word-level edit similarity, including insertions. Scripts without spaces
  /// are compared by character so that an entire sentence is not one token.
  static double speechScore(String expected, String actual) {
    List<String> tokens(String input) {
      final clean = input
          .toLowerCase()
          .replaceAll(
              RegExp(
                  r'''[\s\u2000-\u206f\u3000-\u303f!"#$%&()*+,./:;<=>?@\[\]\\^_`{|}~\-]+'''),
              ' ')
          .trim();
      if (clean.isEmpty) return [];
      if (RegExp(r'[\u3040-\u30ff\u3400-\u9fff]').hasMatch(clean)) {
        return clean
            .replaceAll(' ', '')
            .runes
            .map(String.fromCharCode)
            .toList();
      }
      return clean.split(RegExp(r'\s+'));
    }

    final a = tokens(expected), b = tokens(actual);
    if (a.isEmpty) return 0;
    var previous = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 0; i < a.length; i++) {
      final current = <int>[i + 1];
      for (var j = 0; j < b.length; j++) {
        current.add(math.min(
            current[j] + 1,
            math.min(
                previous[j + 1] + 1, previous[j] + (a[i] == b[j] ? 0 : 1))));
      }
      previous = current;
    }
    return (1 - previous.last / math.max(a.length, b.length)).clamp(0.0, 1.0);
  }

  static Difficulty level(int vocabulary, {double? speech}) {
    final vocabularyScore = (vocabulary / 8000).clamp(0.0, 1.0);
    final score = speech == null
        ? vocabularyScore
        : (vocabularyScore + speech.clamp(0.0, 1.0)) / 2;
    if (score >= .7) return Difficulty.advanced;
    if (score >= .35) return Difficulty.intermediate;
    return Difficulty.beginner;
  }
}

class DifficultyAdjustment {
  static const int highStreakRequired = 8;
  static const int lowStreakRequired = 5;
  static const int highScore = 90;
  static const int lowScore = 50;
  int _high = 0, _low = 0;

  Difficulty record(Difficulty level, int score) {
    _high = score >= highScore ? _high + 1 : 0;
    _low = score < lowScore ? _low + 1 : 0;
    if (_high >= highStreakRequired || _low >= lowStreakRequired) {
      final offset = _high >= highStreakRequired ? 1 : -1;
      _high = _low = 0;
      return Difficulty.values[
          (level.index + offset).clamp(0, Difficulty.values.length - 1)];
    }
    return level;
  }
}
