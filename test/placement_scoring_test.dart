import 'package:flutter_test/flutter_test.dart';
import 'package:guolinguo/features/practice/domain/app_language.dart';
import 'package:guolinguo/features/practice/domain/placement_scoring.dart';

void main() {
  test('vocabulary weights bands and discounts false positives', () {
    expect(PlacementScoring.vocabularySize([1, 1, 1, 1, 1]), 8000);
    expect(
        PlacementScoring.vocabularySize([.5, .5, .5, .5, .5],
            falsePositiveRate: .5),
        0);
    expect(PlacementScoring.vocabularySize([1, 0, 0, 0, 0]), 500);
  });
  test('speech similarity uses normalized word edits', () {
    expect(PlacementScoring.speechScore('Hello, world!', 'hello world'), 1);
    expect(PlacementScoring.speechScore('hello world', 'hello'), .5);
    expect(PlacementScoring.speechScore('你好世界', '你好'), .5);
    expect(PlacementScoring.speechScore('hello', ''), 0);
  });
  test('level supports vocabulary only or combined score', () {
    expect(PlacementScoring.level(0), Difficulty.beginner);
    expect(PlacementScoring.level(4000), Difficulty.intermediate);
    expect(PlacementScoring.level(8000, speech: 1), Difficulty.advanced);
    expect(PlacementScoring.level(8000, speech: 0), Difficulty.intermediate);
  });
  test('adjustment requires consecutive scores and respects limits', () {
    final adjustment = DifficultyAdjustment();
    var level = Difficulty.intermediate;
    for (var i = 0; i < 7; i++) {
      level = adjustment.record(level, 90);
    }
    expect(level, Difficulty.intermediate);
    level = adjustment.record(level, 90);
    expect(level, Difficulty.advanced);
    for (var i = 0; i < 5; i++) {
      level = adjustment.record(level, 49);
    }
    expect(level, Difficulty.intermediate);
    adjustment.record(level, 49);
    adjustment.record(level, 50);
    for (var i = 0; i < 4; i++) {
      level = adjustment.record(level, 49);
    }
    expect(level, Difficulty.intermediate);
  });
}
