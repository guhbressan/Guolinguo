import 'package:flutter_test/flutter_test.dart';
import 'package:guolinguo/features/practice/domain/app_language.dart';
import 'package:guolinguo/features/practice/domain/placement.dart';

void main() {
  test(
      'estimates vocabulary using frequency band widths and guessing correction',
      () {
    expect(estimateVocabulary([1, 1, 0, 0, 0]), 1000);
    expect(estimateVocabulary([1, 1, 1, 1, 1]), 8000);
    expect(
        estimateVocabulary([0.5, 0.5, 0.5, 0.5, 0.5], falsePositiveRate: 0.5),
        0);
  });
  test('scores normalized word edits and clamps insertions', () {
    expect(speechScore('Hello, WORLD!', 'hello world'), 100);
    expect(speechScore('one two', 'one three'), 50);
    expect(speechScore('one', 'two three four'), 0);
    expect(speechScore('one', ''), 0);
  });
  test('combines vocabulary and speech or uses vocabulary alone', () {
    expect(placementLevel(0, []), Difficulty.beginner);
    expect(placementLevel(4000, []), Difficulty.intermediate);
    expect(placementLevel(8000, [100, 100, 100]), Difficulty.advanced);
    expect(placementLevel(8000, [0, 0, 0]), Difficulty.intermediate);
  });
  test('adjusts after consecutive scores and resets on interruption', () {
    var state = const LevelAdjustment(Difficulty.intermediate, 0, 0);
    for (var i = 0; i < 7; i++) {
      state = state.add(90);
    }
    expect(state.level, Difficulty.intermediate);
    state = state.add(89);
    for (var i = 0; i < 8; i++) {
      state = state.add(90);
    }
    expect(state.level, Difficulty.advanced);
    for (var i = 0; i < 5; i++) {
      state = state.add(49);
    }
    expect(state.level, Difficulty.intermediate);
  });
}
