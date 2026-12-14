import 'package:guolinguo/features/practice/domain/app_language.dart';
import 'package:guolinguo/features/practice/domain/playback_rate.dart';

enum DialogueMode {
  continuous,
  independent;

  String get apiValue => name;
  static DialogueMode fromApiValue(String? value) => value == 'independent'
      ? DialogueMode.independent
      : DialogueMode.continuous;
}

class PracticePreferences {
  const PracticePreferences({
    this.dialogueCount = 5,
    this.dialogueMode = DialogueMode.continuous,
    this.difficulty = Difficulty.advanced,
    this.sentenceSize = SentenceSize.medium,
    this.appLanguage = AppLanguage.portuguese,
    this.studyLanguage = AppLanguage.english,
    this.onboardingComplete = false,
    this.placementOffered = false,
    this.voiceProvider = VoiceProvider.device,
    this.voiceName,
    this.voiceLocale,
    this.recentTopics = const <String>[],
    this.pinnedTopics = const <String>[],
    this.removedTopics = const <String>[],
    this.lastTopic = '',
    this.playbackRate = PlaybackRate.normal,
  });

  static const List<int> allowedDialogueCounts = <int>[5, 10, 15, 20];

  /// How many recently practiced contexts are kept before the oldest is
  /// dropped. Pinned contexts don't count towards this.
  static const int maxRecentTopics = 12;

  /// Suggestions that ship with the app; they appear after the user's own
  /// pinned and recent contexts.
  static const List<String> defaultTopics = <String>[
    'Tecnologia e IA',
    'Viagens',
    'Vida social',
    'Trabalho',
    'Negociação',
    'Academia'
  ];
  final int dialogueCount;
  final DialogueMode dialogueMode;
  final Difficulty difficulty;
  final SentenceSize sentenceSize;
  final AppLanguage appLanguage;
  final AppLanguage studyLanguage;
  final bool onboardingComplete;
  final bool placementOffered;
  final VoiceProvider voiceProvider;
  final String? voiceName;
  final String? voiceLocale;

  /// Contexts already practiced, most recent first, capped at
  /// [maxRecentTopics].
  final List<String> recentTopics;

  /// Contexts the user pinned (long press). They lead the list and are never
  /// dropped by the [maxRecentTopics] cap.
  final List<String> pinnedTopics;

  /// Suggestions the user deleted. Built-ins are kept in [defaultTopics] and
  /// filtered out here, so deleting one is undoable and survives updates.
  final List<String> removedTopics;
  final String lastTopic;
  final PlaybackRate playbackRate;

  /// Pinned first, then recent history, then the built-in suggestions —
  /// without duplicates or anything the user deleted.
  List<String> get allTopics {
    final seen = <String>{};
    return <String>[...pinnedTopics, ...recentTopics, ...defaultTopics]
        .where((topic) => !removedTopics.contains(topic) && seen.add(topic))
        .toList();
  }

  /// Returns a copy with [topic] recorded as the newest history entry.
  /// Pinned contexts are left untouched — they already lead the list.
  PracticePreferences withRecentTopic(String topic) {
    final value = topic.trim();
    if (value.isEmpty || pinnedTopics.contains(value)) return this;
    return copyWith(
      recentTopics: <String>[
        value,
        ...recentTopics.where((item) => item != value)
      ].take(maxRecentTopics).toList(),
      removedTopics: removedTopics.where((item) => item != value).toList(),
    );
  }

  /// Returns a copy with [topic] pinned or unpinned. Pinning also clears it
  /// from the history so it isn't listed twice.
  PracticePreferences togglePinned(String topic) => pinnedTopics.contains(topic)
      ? copyWith(
          pinnedTopics: pinnedTopics.where((item) => item != topic).toList(),
          recentTopics: <String>[
            topic,
            ...recentTopics.where((item) => item != topic)
          ].take(maxRecentTopics).toList())
      : copyWith(
          pinnedTopics: <String>[...pinnedTopics, topic],
          recentTopics: recentTopics.where((item) => item != topic).toList());

  PracticePreferences copyWith({
    int? dialogueCount,
    DialogueMode? dialogueMode,
    Difficulty? difficulty,
    SentenceSize? sentenceSize,
    AppLanguage? appLanguage,
    AppLanguage? studyLanguage,
    bool? onboardingComplete,
    bool? placementOffered,
    VoiceProvider? voiceProvider,
    String? voiceName,
    String? voiceLocale,
    List<String>? recentTopics,
    List<String>? pinnedTopics,
    List<String>? removedTopics,
    String? lastTopic,
    PlaybackRate? playbackRate,
    bool clearVoice = false,
  }) =>
      PracticePreferences(
        dialogueCount: dialogueCount ?? this.dialogueCount,
        dialogueMode: dialogueMode ?? this.dialogueMode,
        difficulty: difficulty ?? this.difficulty,
        sentenceSize: sentenceSize ?? this.sentenceSize,
        appLanguage: appLanguage ?? this.appLanguage,
        studyLanguage: studyLanguage ?? this.studyLanguage,
        onboardingComplete: onboardingComplete ?? this.onboardingComplete,
        placementOffered: placementOffered ?? this.placementOffered,
        voiceProvider: voiceProvider ?? this.voiceProvider,
        voiceName: clearVoice ? null : voiceName ?? this.voiceName,
        voiceLocale: clearVoice ? null : voiceLocale ?? this.voiceLocale,
        recentTopics: recentTopics ?? this.recentTopics,
        pinnedTopics: pinnedTopics ?? this.pinnedTopics,
        removedTopics: removedTopics ?? this.removedTopics,
        lastTopic: lastTopic ?? this.lastTopic,
        playbackRate: playbackRate ?? this.playbackRate,
      );

  static int normalizeDialogueCount(int? value) =>
      allowedDialogueCounts.contains(value) ? value! : 5;
}
