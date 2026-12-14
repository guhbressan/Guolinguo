import 'package:flutter_test/flutter_test.dart';
import 'package:guolinguo/features/practice/domain/practice_preferences.dart';

void main() {
  test('records a practiced context at the head of the history', () {
    final value =
        const PracticePreferences().withRecentTopic('  pedir um café  ');

    expect(value.recentTopics, <String>['pedir um café']);
    expect(value.allTopics.first, 'pedir um café');
  });

  test('moves a repeated context back to the top instead of duplicating it', () {
    final value = const PracticePreferences()
        .withRecentTopic('entrevista')
        .withRecentTopic('aeroporto')
        .withRecentTopic('entrevista');

    expect(value.recentTopics, <String>['entrevista', 'aeroporto']);
  });

  test('keeps only the newest ${PracticePreferences.maxRecentTopics} contexts',
      () {
    var value = const PracticePreferences();
    for (var i = 1; i <= PracticePreferences.maxRecentTopics + 3; i++) {
      value = value.withRecentTopic('contexto $i');
    }

    expect(value.recentTopics.length, PracticePreferences.maxRecentTopics);
    expect(value.recentTopics.first,
        'contexto ${PracticePreferences.maxRecentTopics + 3}');
    expect(value.recentTopics, isNot(contains('contexto 1')));
  });

  test('a pinned context leads the list and survives the history cap', () {
    var value = const PracticePreferences()
        .withRecentTopic('reunião importante')
        .togglePinned('reunião importante');
    for (var i = 1; i <= PracticePreferences.maxRecentTopics + 3; i++) {
      value = value.withRecentTopic('contexto $i');
    }

    expect(value.pinnedTopics, <String>['reunião importante']);
    expect(value.recentTopics, isNot(contains('reunião importante')));
    expect(value.allTopics.first, 'reunião importante');
  });

  test('unpinning returns the context to the history', () {
    final value = const PracticePreferences()
        .togglePinned('viagem')
        .togglePinned('viagem');

    expect(value.pinnedTopics, isEmpty);
    expect(value.recentTopics, contains('viagem'));
  });

  test('deleted contexts disappear from the list, built-ins included', () {
    const removed = PracticePreferences.defaultTopics;
    final value =
        const PracticePreferences().copyWith(removedTopics: [removed.first]);

    expect(value.allTopics, isNot(contains(removed.first)));
    expect(value.allTopics, contains(removed[1]));
  });

  test('built-in suggestions follow the user own contexts without repeating',
      () {
    final value = const PracticePreferences().withRecentTopic('Viagens');

    expect(value.allTopics.first, 'Viagens');
    expect(value.allTopics.where((topic) => topic == 'Viagens').length, 1);
  });
}
