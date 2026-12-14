import 'package:flutter/widgets.dart';
import 'package:guolinguo/features/practice/domain/placement.dart';
import 'package:guolinguo/features/progress/domain/progress_state.dart';
import 'package:guolinguo/features/progress/services/progress_service.dart';
import 'package:guolinguo/features/practice/domain/practice_preferences.dart';
import 'package:guolinguo/features/practice/services/api_key_service.dart';
import 'package:guolinguo/features/practice/services/practice_preferences_service.dart';
import 'package:guolinguo/features/practice/services/recording_service.dart';

class AppController extends ChangeNotifier {
  AppController(
      {PracticePreferencesService? preferencesService,
      ApiKeyService? apiKeyService,
      ProgressService? progressService})
      : _preferencesService =
            preferencesService ?? PracticePreferencesService(),
        _apiKeyService = apiKeyService ?? ApiKeyService(),
        _progressService = progressService ?? ProgressService();
  final PracticePreferencesService _preferencesService;
  final ApiKeyService _apiKeyService;
  final ProgressService _progressService;
  PracticePreferences preferences = const PracticePreferences();
  ProgressState progress = ProgressState.fresh();
  String? apiKey;
  bool initialized = false;
  LevelAdjustment? _adjustment;

  bool get hasApiKey => apiKey?.trim().isNotEmpty == true;
  String get maskedApiKey => _apiKeyService.masked(apiKey);

  Future<void> initialize() async {
    preferences = await _preferencesService.load();
    apiKey = await _apiKeyService.read();
    progress = await _progressService.load();
    initialized = true;
    notifyListeners();
  }

  Future<ProgressUpdate> recordPractice({
    required String recognizedText,
    required String phraseText,
    required int score,
    required Duration studyDuration,
    required Duration speakingDuration,
    DateTime? now,
  }) async {
    final current = _adjustment;
    _adjustment = (current == null || current.level != preferences.difficulty
            ? LevelAdjustment(preferences.difficulty, 0, 0)
            : current)
        .add(score);
    if (_adjustment!.level != preferences.difficulty) {
      await savePreferences(
          preferences.copyWith(difficulty: _adjustment!.level));
    }
    final update = progress.recordPractice(
      now: now ?? DateTime.now(),
      recognizedText: recognizedText,
      phraseText: phraseText,
      score: score,
      studyDuration: studyDuration,
      speakingDuration: speakingDuration,
    );
    progress = update.state;
    notifyListeners();
    await _progressService.save(progress);
    return update;
  }

  Future<void> updateProgressProfile({
    required String name,
    required int avatarIndex,
  }) async {
    final normalizedName = name.trim();
    if (normalizedName.length < 3 || normalizedName.length > 24) return;
    progress = progress.updateProfile(
      name: normalizedName,
      avatar: avatarIndex,
    );
    notifyListeners();
    await _progressService.save(progress);
  }

  Future<void> updateDailyStudyMinutesGoal(int minutes) async {
    progress = progress.updateDailyStudyMinutesGoal(minutes);
    notifyListeners();
    await _progressService.save(progress);
  }

  Future<void> savePreferences(PracticePreferences value) async {
    preferences = value;
    await _preferencesService.save(value);
    notifyListeners();
  }

  Future<void> saveApiKey(String value) async {
    apiKey = value.trim();
    await _apiKeyService.save(apiKey!);
    notifyListeners();
  }

  Future<void> removeApiKey() async {
    apiKey = null;
    await _apiKeyService.remove();
    notifyListeners();
  }

  Future<void> completeOnboarding(PracticePreferences value, String key) async {
    await saveApiKey(key);
    await savePreferences(value.copyWith(onboardingComplete: true));
  }

  Future<void> factoryReset() async {
    try {
      await _preferencesService.resetPreferences();
    } on Object {
      // Preferences plugin may be missing in tests.
    }
    try {
      await _apiKeyService.remove();
    } on Object {
      // Secure storage is unavailable in some test/desktop runs.
    }
    try {
      await _progressService.clear();
    } on Object {
      // Shared preferences may be unavailable in tests.
    }
    await RecordingService.deleteTemporaryTakes();
    preferences = const PracticePreferences();
    apiKey = null;
    progress = ProgressState.fresh();
    notifyListeners();
  }
}

class AppScope extends InheritedNotifier<AppController> {
  const AppScope(
      {required AppController controller, required super.child, super.key})
      : super(notifier: controller);
  static AppController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found');
    return scope!.notifier!;
  }
}
