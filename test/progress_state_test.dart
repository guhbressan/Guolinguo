import 'package:flutter_test/flutter_test.dart';
import 'package:guolinguo/features/progress/domain/progress_state.dart';

void main() {
  ProgressState completeGoal(ProgressState state, DateTime day) {
    var current = state;
    for (var index = 0; index < 5; index++) {
      current = current
          .recordPractice(
            now: day,
            recognizedText: 'hello world',
            phraseText: 'phrase $index on ${ProgressState.dayKey(day)}',
            score: 80,
            studyDuration: const Duration(seconds: 12),
            speakingDuration: const Duration(seconds: 12),
          )
          .state;
    }
    return current;
  }

  test('creates a safe local profile with one streak protection', () {
    final state = ProgressState.fresh(now: DateTime(2026, 9, 4));

    expect(state.displayName.length, greaterThanOrEqualTo(3));
    expect(state.avatarIndex, inInclusiveRange(0, 5));
    expect(state.streakFreezes, 1);
    expect(state.dailyStudyMinutesGoal, 1);
    expect(state.dailyGoalCompleted, isFalse);
  });

  test('counts valid words, phrases, time, score and local points', () {
    final first = ProgressState.fresh(now: DateTime(2026, 9, 4));
    final update = first.recordPractice(
      now: DateTime(2026, 9, 4, 10),
      recognizedText: "I'm speaking English today",
      phraseText: 'I am speaking English today.',
      score: 90,
      studyDuration: const Duration(seconds: 70),
      speakingDuration: const Duration(seconds: 12),
    );

    expect(update.pointsEarned, 24);
    expect(update.state.totalWords, 4);
    expect(update.state.totalPhrases, 1);
    expect(update.state.totalStudySeconds, 70);
    expect(update.state.totalSpeakingSeconds, 12);
    expect(update.state.averageScore, 90);
  });

  test('awards the new phrase bonus only once', () {
    final first = ProgressState.fresh(now: DateTime(2026, 9, 4));
    final newPhrase = first.recordPractice(
      now: DateTime(2026, 9, 4),
      recognizedText: 'good morning',
      phraseText: 'Good morning!',
      score: 100,
      studyDuration: const Duration(seconds: 30),
      speakingDuration: const Duration(seconds: 5),
    );
    final repeated = newPhrase.state.recordPractice(
      now: DateTime(2026, 9, 4),
      recognizedText: 'good morning',
      phraseText: 'Good morning!',
      score: 100,
      studyDuration: const Duration(seconds: 30),
      speakingDuration: const Duration(seconds: 5),
    );

    expect(newPhrase.pointsEarned, 25);
    expect(repeated.pointsEarned, 20);
  });

  test('completes the daily goal and advances consecutive streaks', () {
    var state = ProgressState.fresh(now: DateTime(2026, 9, 4));
    state = completeGoal(state, DateTime(2026, 9, 4));

    expect(state.dailyGoalCompleted, isTrue);
    expect(state.todayPhrases, 5);
    expect(state.todayStudySeconds, 60);
    expect(state.currentStreak, 1);
    expect(state.bestStreak, 1);
    expect(state.completedDays, contains('2026-09-04'));

    state = completeGoal(state, DateTime(2026, 9, 5));
    expect(state.currentStreak, 2);
    expect(state.bestStreak, 2);
  });

  test('uses one protection for a missed day and then resets without it', () {
    var state = ProgressState.fresh(now: DateTime(2026, 9, 1));
    state = completeGoal(state, DateTime(2026, 9, 1));
    state = completeGoal(state, DateTime(2026, 9, 3));

    expect(state.currentStreak, 3);
    expect(state.streakFreezes, 0);

    state = completeGoal(state, DateTime(2026, 9, 5));
    expect(state.currentStreak, 1);
    expect(state.bestStreak, 3);
  });

  test('allows a custom daily goal from 1 to 60 minutes', () {
    final state = ProgressState.fresh(now: DateTime(2026, 9, 4));

    expect(state.updateDailyStudyMinutesGoal(25).dailyStudyMinutesGoal, 25);
    expect(state.updateDailyStudyMinutesGoal(0).dailyStudyMinutesGoal, 1);
    expect(state.updateDailyStudyMinutesGoal(90).dailyStudyMinutesGoal, 60);
  });

  test('completes today when a lowered custom goal is already reached', () {
    var state = ProgressState.fresh(now: DateTime(2026, 9, 4))
        .updateDailyStudyMinutesGoal(5, now: DateTime(2026, 9, 4));
    for (var index = 0; index < 5; index++) {
      state = state
          .recordPractice(
            now: DateTime(2026, 9, 4),
            recognizedText: 'hello world',
            phraseText: 'custom phrase $index',
            score: 80,
            studyDuration: const Duration(seconds: 12),
            speakingDuration: const Duration(seconds: 5),
          )
          .state;
    }

    expect(state.dailyGoalCompleted, isFalse);
    final pointsBeforeChange = state.totalPoints;
    state = state.updateDailyStudyMinutesGoal(1, now: DateTime(2026, 9, 4));

    expect(state.dailyGoalCompleted, isTrue);
    expect(state.currentStreak, 1);
    expect(state.totalPoints, pointsBeforeChange + 30);
    expect(state.completedDays, contains('2026-09-04'));
  });

  test('old saved progress receives the new one-minute default', () {
    final original = ProgressState.fresh(now: DateTime(2026, 9, 4));
    final legacyJson = Map<String, Object?>.from(original.toJson())
      ..remove('dailyStudyMinutesGoal');

    final loaded = ProgressState.fromJson(
      legacyJson,
      now: DateTime(2026, 9, 4),
    );

    expect(loaded.dailyStudyMinutesGoal, 1);
  });
}
