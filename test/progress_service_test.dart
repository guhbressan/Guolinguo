import 'package:flutter_test/flutter_test.dart';
import 'package:guolinguo/core/app/app_controller.dart';
import 'package:guolinguo/features/progress/services/progress_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('persists the generated profile and progress locally', () async {
    final service = ProgressService();
    final created = await service.load(now: DateTime(2026, 9, 4));
    final changed = created
        .updateProfile(name: 'Gustavo', avatar: 3)
        .updateDailyStudyMinutesGoal(37, now: DateTime(2026, 9, 4));
    await service.save(changed);

    final loaded = await service.load(now: DateTime(2026, 9, 4));

    expect(loaded.displayName, 'Gustavo');
    expect(loaded.avatarIndex, 3);
    expect(loaded.streakFreezes, 1);
    expect(loaded.dailyStudyMinutesGoal, 37);
  });

  test('clears persisted progress so the next load is fresh', () async {
    final service = ProgressService();
    final created = await service.load(now: DateTime(2026, 9, 4));
    await service.save(created.updateProfile(name: 'Gustavo', avatar: 3));
    await service.clear();

    final loaded = await service.load(now: DateTime(2026, 9, 4));
    expect(loaded.displayName, isNot('Gustavo'));
  });

  test('factoryReset clears progress, preferences and the API key', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'practice_onboarding_complete': true,
      'practice_last_topic': 'hotel',
    });
    final controller = AppController();
    await controller.initialize();
    controller.progress =
        controller.progress.updateProfile(name: 'Gustavo', avatar: 2);
    controller.apiKey = 'test-key-not-secret';
    await controller.factoryReset();

    expect(controller.apiKey, isNull);
    expect(controller.preferences.onboardingComplete, isFalse);
    expect(controller.preferences.lastTopic, isEmpty);
    expect(controller.progress.displayName, isNot('Gustavo'));
  });
}
