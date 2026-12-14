class ProgressState {
  const ProgressState({
    required this.displayName,
    required this.avatarIndex,
    required this.totalPoints,
    required this.totalWords,
    required this.totalPhrases,
    required this.totalStudySeconds,
    required this.totalSpeakingSeconds,
    required this.scoreTotal,
    required this.scoreCount,
    required this.currentStreak,
    required this.bestStreak,
    required this.streakFreezes,
    required this.todayKey,
    required this.todayPoints,
    required this.todayPhrases,
    required this.todayStudySeconds,
    required this.dailyStudyMinutesGoal,
    required this.lastCompletedDay,
    required this.completedDays,
    required this.practicedPhraseKeys,
  });

  static const int dailyPhraseGoal = 5;
  static const int defaultDailyStudyMinutesGoal = 1;
  static const int minimumDailyStudyMinutesGoal = 1;
  static const int maximumDailyStudyMinutesGoal = 60;

  final String displayName;
  final int avatarIndex;
  final int totalPoints;
  final int totalWords;
  final int totalPhrases;
  final int totalStudySeconds;
  final int totalSpeakingSeconds;
  final int scoreTotal;
  final int scoreCount;
  final int currentStreak;
  final int bestStreak;
  final int streakFreezes;
  final String todayKey;
  final int todayPoints;
  final int todayPhrases;
  final int todayStudySeconds;
  final int dailyStudyMinutesGoal;
  final String? lastCompletedDay;
  final List<String> completedDays;
  final List<String> practicedPhraseKeys;

  double get averageScore => scoreCount == 0 ? 0 : scoreTotal / scoreCount;
  int get dailyStudySecondsGoal => dailyStudyMinutesGoal * 60;
  bool get dailyGoalCompleted =>
      completedDays.contains(todayKey) ||
      (todayPhrases >= dailyPhraseGoal &&
          todayStudySeconds >= dailyStudySecondsGoal);

  factory ProgressState.fresh({DateTime? now}) {
    final instant = now ?? DateTime.now();
    final seed = instant.microsecondsSinceEpoch.abs();
    const adjectives = <String>[
      'Falante',
      'Curioso',
      'Brilhante',
      'Corajoso',
      'Viajante',
      'Fluente'
    ];
    const nouns = <String>[
      'Azul',
      'Global',
      'Solar',
      'Livre',
      'Veloz',
      'Criativo'
    ];
    final name =
        '${adjectives[seed % adjectives.length]}${nouns[(seed ~/ 7) % nouns.length]}${(seed % 9000) + 1000}';
    return ProgressState(
      displayName: name,
      avatarIndex: seed % 6,
      totalPoints: 0,
      totalWords: 0,
      totalPhrases: 0,
      totalStudySeconds: 0,
      totalSpeakingSeconds: 0,
      scoreTotal: 0,
      scoreCount: 0,
      currentStreak: 0,
      bestStreak: 0,
      streakFreezes: 1,
      todayKey: dayKey(instant),
      todayPoints: 0,
      todayPhrases: 0,
      todayStudySeconds: 0,
      dailyStudyMinutesGoal: defaultDailyStudyMinutesGoal,
      lastCompletedDay: null,
      completedDays: const <String>[],
      practicedPhraseKeys: const <String>[],
    );
  }

  ProgressState rolledTo(DateTime now) {
    final key = dayKey(now);
    if (todayKey == key) return this;
    var visibleStreak = currentStreak;
    final lastDay = parseDay(lastCompletedDay);
    if (lastDay != null) {
      final gap = calendarDaysBetween(lastDay, now);
      if (gap > 2 || (gap == 2 && streakFreezes == 0)) {
        visibleStreak = 0;
      }
    }
    return _copy(
      todayKey: key,
      todayPoints: 0,
      todayPhrases: 0,
      todayStudySeconds: 0,
      currentStreak: visibleStreak,
    );
  }

  ProgressUpdate recordPractice({
    required DateTime now,
    required String recognizedText,
    required String phraseText,
    required int score,
    required Duration studyDuration,
    required Duration speakingDuration,
  }) {
    final base = rolledTo(now);
    final words = countWords(recognizedText);
    final phraseKey = normalizePhrase(phraseText);
    final isNewPhrase =
        phraseKey.isNotEmpty && !base.practicedPhraseKeys.contains(phraseKey);
    var points = 10 + (score.clamp(0, 100) / 10).round();
    if (isNewPhrase) points += 5;

    final studySeconds = studyDuration.inSeconds.clamp(1, 10 * 60);
    final speakingSeconds = speakingDuration.inSeconds.clamp(1, 60);
    final phrasesToday = base.todayPhrases + 1;
    final studyToday = base.todayStudySeconds + studySeconds;
    final isComplete =
        phrasesToday >= dailyPhraseGoal && studyToday >= dailyStudySecondsGoal;
    final goalJustCompleted =
        !base.completedDays.contains(base.todayKey) && isComplete;
    if (goalJustCompleted) points += 30;

    var streak = base.currentStreak;
    var bestStreak = base.bestStreak;
    var freezes = base.streakFreezes;
    var lastCompleted = base.lastCompletedDay;
    final completed = List<String>.from(base.completedDays);
    if (goalJustCompleted) {
      final previous = parseDay(lastCompleted);
      final gap = previous == null ? 0 : calendarDaysBetween(previous, now);
      if (previous == null || gap <= 0) {
        streak = streak == 0 ? 1 : streak;
      } else if (gap == 1) {
        streak = streak + 1;
      } else if (gap == 2 && freezes > 0) {
        freezes -= 1;
        streak = streak + 2;
      } else {
        streak = 1;
      }
      if (streak > bestStreak) bestStreak = streak;
      if (streak > 0 && streak % 7 == 0 && freezes == 0) freezes = 1;
      lastCompleted = base.todayKey;
      if (!completed.contains(base.todayKey)) completed.add(base.todayKey);
    }

    final phrases = List<String>.from(base.practicedPhraseKeys);
    if (isNewPhrase) {
      phrases.add(phraseKey);
      if (phrases.length > 500) phrases.removeAt(0);
    }

    final next = base._copy(
      totalPoints: base.totalPoints + points,
      totalWords: base.totalWords + words,
      totalPhrases: base.totalPhrases + 1,
      totalStudySeconds: base.totalStudySeconds + studySeconds,
      totalSpeakingSeconds: base.totalSpeakingSeconds + speakingSeconds,
      scoreTotal: base.scoreTotal + score.clamp(0, 100),
      scoreCount: base.scoreCount + 1,
      currentStreak: streak,
      bestStreak: bestStreak,
      streakFreezes: freezes,
      todayPoints: base.todayPoints + points,
      todayPhrases: phrasesToday,
      todayStudySeconds: studyToday,
      lastCompletedDay: lastCompleted,
      completedDays: completed,
      practicedPhraseKeys: phrases,
    );
    return ProgressUpdate(
      state: next,
      pointsEarned: points,
      goalJustCompleted: goalJustCompleted,
    );
  }

  ProgressState updateProfile({required String name, required int avatar}) =>
      _copy(
        displayName: name.trim(),
        avatarIndex: avatar.clamp(0, 5),
      );

  ProgressState updateDailyStudyMinutesGoal(int minutes, {DateTime? now}) {
    final instant = now ?? DateTime.now();
    final updated = rolledTo(instant)._copy(
      dailyStudyMinutesGoal: minutes.clamp(
        minimumDailyStudyMinutesGoal,
        maximumDailyStudyMinutesGoal,
      ),
    );
    final alreadyCompleted = updated.completedDays.contains(updated.todayKey);
    if (alreadyCompleted || !updated.dailyGoalCompleted) return updated;

    var streak = updated.currentStreak;
    var bestStreak = updated.bestStreak;
    var freezes = updated.streakFreezes;
    final previous = parseDay(updated.lastCompletedDay);
    final gap = previous == null ? 0 : calendarDaysBetween(previous, instant);
    if (previous == null || gap <= 0) {
      streak = streak == 0 ? 1 : streak;
    } else if (gap == 1) {
      streak += 1;
    } else if (gap == 2 && freezes > 0) {
      freezes -= 1;
      streak += 2;
    } else {
      streak = 1;
    }
    if (streak > bestStreak) bestStreak = streak;
    if (streak > 0 && streak % 7 == 0 && freezes == 0) freezes = 1;
    final completed = List<String>.from(updated.completedDays)
      ..add(updated.todayKey);
    return updated._copy(
      totalPoints: updated.totalPoints + 30,
      todayPoints: updated.todayPoints + 30,
      currentStreak: streak,
      bestStreak: bestStreak,
      streakFreezes: freezes,
      lastCompletedDay: updated.todayKey,
      completedDays: completed,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'displayName': displayName,
        'avatarIndex': avatarIndex,
        'totalPoints': totalPoints,
        'totalWords': totalWords,
        'totalPhrases': totalPhrases,
        'totalStudySeconds': totalStudySeconds,
        'totalSpeakingSeconds': totalSpeakingSeconds,
        'scoreTotal': scoreTotal,
        'scoreCount': scoreCount,
        'currentStreak': currentStreak,
        'bestStreak': bestStreak,
        'streakFreezes': streakFreezes,
        'todayKey': todayKey,
        'todayPoints': todayPoints,
        'todayPhrases': todayPhrases,
        'todayStudySeconds': todayStudySeconds,
        'dailyStudyMinutesGoal': dailyStudyMinutesGoal,
        'lastCompletedDay': lastCompletedDay,
        'completedDays': completedDays,
        'practicedPhraseKeys': practicedPhraseKeys,
      };

  factory ProgressState.fromJson(Map<String, Object?> json, {DateTime? now}) {
    final fallback = ProgressState.fresh(now: now);
    return ProgressState(
      displayName: _string(json['displayName'], fallback.displayName),
      avatarIndex: _integer(json['avatarIndex'], fallback.avatarIndex),
      totalPoints: _integer(json['totalPoints']),
      totalWords: _integer(json['totalWords']),
      totalPhrases: _integer(json['totalPhrases']),
      totalStudySeconds: _integer(json['totalStudySeconds']),
      totalSpeakingSeconds: _integer(json['totalSpeakingSeconds']),
      scoreTotal: _integer(json['scoreTotal']),
      scoreCount: _integer(json['scoreCount']),
      currentStreak: _integer(json['currentStreak']),
      bestStreak: _integer(json['bestStreak']),
      streakFreezes: _integer(json['streakFreezes'], 1).clamp(0, 1),
      todayKey: _string(json['todayKey'], fallback.todayKey),
      todayPoints: _integer(json['todayPoints']),
      todayPhrases: _integer(json['todayPhrases']),
      todayStudySeconds: _integer(json['todayStudySeconds']),
      dailyStudyMinutesGoal: _integer(
        json['dailyStudyMinutesGoal'],
        defaultDailyStudyMinutesGoal,
      ).clamp(
        minimumDailyStudyMinutesGoal,
        maximumDailyStudyMinutesGoal,
      ),
      lastCompletedDay: json['lastCompletedDay'] is String
          ? json['lastCompletedDay']! as String
          : null,
      completedDays: _strings(json['completedDays']),
      practicedPhraseKeys: _strings(json['practicedPhraseKeys']),
    ).rolledTo(now ?? DateTime.now());
  }

  ProgressState _copy({
    String? displayName,
    int? avatarIndex,
    int? totalPoints,
    int? totalWords,
    int? totalPhrases,
    int? totalStudySeconds,
    int? totalSpeakingSeconds,
    int? scoreTotal,
    int? scoreCount,
    int? currentStreak,
    int? bestStreak,
    int? streakFreezes,
    String? todayKey,
    int? todayPoints,
    int? todayPhrases,
    int? todayStudySeconds,
    int? dailyStudyMinutesGoal,
    String? lastCompletedDay,
    List<String>? completedDays,
    List<String>? practicedPhraseKeys,
  }) =>
      ProgressState(
        displayName: displayName ?? this.displayName,
        avatarIndex: avatarIndex ?? this.avatarIndex,
        totalPoints: totalPoints ?? this.totalPoints,
        totalWords: totalWords ?? this.totalWords,
        totalPhrases: totalPhrases ?? this.totalPhrases,
        totalStudySeconds: totalStudySeconds ?? this.totalStudySeconds,
        totalSpeakingSeconds: totalSpeakingSeconds ?? this.totalSpeakingSeconds,
        scoreTotal: scoreTotal ?? this.scoreTotal,
        scoreCount: scoreCount ?? this.scoreCount,
        currentStreak: currentStreak ?? this.currentStreak,
        bestStreak: bestStreak ?? this.bestStreak,
        streakFreezes: streakFreezes ?? this.streakFreezes,
        todayKey: todayKey ?? this.todayKey,
        todayPoints: todayPoints ?? this.todayPoints,
        todayPhrases: todayPhrases ?? this.todayPhrases,
        todayStudySeconds: todayStudySeconds ?? this.todayStudySeconds,
        dailyStudyMinutesGoal:
            dailyStudyMinutesGoal ?? this.dailyStudyMinutesGoal,
        lastCompletedDay: lastCompletedDay ?? this.lastCompletedDay,
        completedDays: completedDays ?? this.completedDays,
        practicedPhraseKeys: practicedPhraseKeys ?? this.practicedPhraseKeys,
      );

  static int countWords(String text) => RegExp(
        r"[\p{L}\p{N}]+(?:['’\-][\p{L}\p{N}]+)*",
        unicode: true,
      ).allMatches(text).length;

  static String normalizePhrase(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
      .trim();

  static String dayKey(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  static DateTime? parseDay(String? value) {
    if (value == null) return null;
    return DateTime.tryParse(value);
  }

  static int calendarDaysBetween(DateTime from, DateTime to) {
    final first = DateTime(from.year, from.month, from.day);
    final second = DateTime(to.year, to.month, to.day);
    return second.difference(first).inDays;
  }

  static int _integer(Object? value, [int fallback = 0]) =>
      value is num ? value.round() : fallback;
  static String _string(Object? value, String fallback) =>
      value is String && value.trim().isNotEmpty ? value.trim() : fallback;
  static List<String> _strings(Object? value) => value is List
      ? value.whereType<String>().toList(growable: false)
      : const <String>[];
}

class ProgressUpdate {
  const ProgressUpdate({
    required this.state,
    required this.pointsEarned,
    required this.goalJustCompleted,
  });
  final ProgressState state;
  final int pointsEarned;
  final bool goalJustCompleted;
}
