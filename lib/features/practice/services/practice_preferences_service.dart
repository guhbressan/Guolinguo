import 'package:guolinguo/features/practice/domain/app_language.dart';
import 'package:guolinguo/features/practice/domain/practice_preferences.dart';
import 'package:guolinguo/features/practice/domain/playback_rate.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PracticePreferencesService {
  static const String _prefix = 'practice_';

  Future<PracticePreferences> load() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      return PracticePreferences(
        dialogueCount: PracticePreferences.normalizeDialogueCount(
            preferences.getInt('${_prefix}dialogue_count')),
        dialogueMode: DialogueMode.fromApiValue(
            preferences.getString('${_prefix}dialogue_mode')),
        difficulty:
            Difficulty.fromValue(preferences.getString('${_prefix}difficulty')),
        sentenceSize: SentenceSize.fromValue(
            preferences.getString('${_prefix}sentence_size')),
        appLanguage: AppLanguage.fromCode(
            preferences.getString('${_prefix}app_language')),
        studyLanguage: AppLanguage.fromCode(
            preferences.getString('${_prefix}study_language'),
            fallback: AppLanguage.english),
        onboardingComplete:
            preferences.getBool('${_prefix}onboarding_complete') ?? false,
        placementOffered: preferences.getBool('${_prefix}placement_offered') ??
            (preferences.getBool('${_prefix}onboarding_complete') ?? false),
        voiceProvider:
            preferences.getString('${_prefix}voice_provider') == 'groq'
                ? VoiceProvider.groq
                : VoiceProvider.device,
        voiceName: preferences.getString('${_prefix}voice_name'),
        voiceLocale: preferences.getString('${_prefix}voice_locale'),
        recentTopics:
            preferences.getStringList('${_prefix}recent_topics') ?? const [],
        pinnedTopics:
            preferences.getStringList('${_prefix}pinned_topics') ?? const [],
        removedTopics:
            preferences.getStringList('${_prefix}removed_topics') ?? const [],
        lastTopic: preferences.getString('${_prefix}last_topic') ?? '',
        playbackRate: PlaybackRate.fromName(
            preferences.getString('${_prefix}playback_rate')),
      );
    } on Object {
      return const PracticePreferences();
    }
  }

  Future<void> save(PracticePreferences value) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt('${_prefix}dialogue_count', value.dialogueCount);
    await preferences.setString(
        '${_prefix}dialogue_mode', value.dialogueMode.apiValue);
    await preferences.setString(
        '${_prefix}difficulty', value.difficulty.apiValue);
    await preferences.setString(
        '${_prefix}sentence_size', value.sentenceSize.apiValue);
    await preferences.setString(
        '${_prefix}app_language', value.appLanguage.code);
    await preferences.setString(
        '${_prefix}study_language', value.studyLanguage.code);
    await preferences.setBool(
        '${_prefix}onboarding_complete', value.onboardingComplete);
    await preferences.setBool(
        '${_prefix}placement_offered', value.placementOffered);
    await preferences.setString(
        '${_prefix}voice_provider', value.voiceProvider.name);
    if (value.voiceName == null) {
      await preferences.remove('${_prefix}voice_name');
    } else {
      await preferences.setString('${_prefix}voice_name', value.voiceName!);
    }
    if (value.voiceLocale == null) {
      await preferences.remove('${_prefix}voice_locale');
    } else {
      await preferences.setString('${_prefix}voice_locale', value.voiceLocale!);
    }
    await preferences.setStringList(
        '${_prefix}recent_topics', value.recentTopics);
    await preferences.setStringList(
        '${_prefix}pinned_topics', value.pinnedTopics);
    await preferences.setStringList(
        '${_prefix}removed_topics', value.removedTopics);
    await preferences.setString('${_prefix}last_topic', value.lastTopic);
    await preferences.setString(
        '${_prefix}playback_rate', value.playbackRate.name);
  }

  Future<void> resetPreferences() async {
    final preferences = await SharedPreferences.getInstance();
    final keys =
        preferences.getKeys().where((key) => key.startsWith(_prefix)).toList();
    for (final key in keys) {
      await preferences.remove(key);
    }
  }
}
