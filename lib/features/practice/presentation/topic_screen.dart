import 'package:flutter/material.dart';
import 'package:guolinguo/core/app/app_controller.dart';
import 'package:guolinguo/core/app/app_info.dart';
import 'package:guolinguo/core/localization/app_strings.dart';
import 'package:guolinguo/core/theme/app_theme.dart';
import 'package:guolinguo/features/progress/domain/progress_state.dart';
import 'package:guolinguo/features/progress/presentation/progress_avatar.dart';
import 'package:guolinguo/features/progress/presentation/progress_screen.dart';
import 'package:guolinguo/features/practice/domain/practice_preferences.dart';
import 'package:guolinguo/features/practice/presentation/practice_screen.dart';
import 'package:guolinguo/features/practice/presentation/settings_screen.dart';
import 'package:guolinguo/features/practice/services/lesson_service.dart';

class TopicScreen extends StatefulWidget {
  const TopicScreen({super.key});
  @override
  State<TopicScreen> createState() => _TopicScreenState();
}

class _TopicScreenState extends State<TopicScreen> {
  final TextEditingController _topic = TextEditingController();
  final LessonService _lessonService = LessonService();
  bool _generating = false, _restoredLastTopic = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_restoredLastTopic) {
      _restoredLastTopic = true;
      _topic.text = AppScope.of(context).preferences.lastTopic;
    }
  }

  @override
  void dispose() {
    _topic.dispose();
    super.dispose();
  }

  Future<void> _togglePinned(AppController controller, String topic) =>
      controller.savePreferences(controller.preferences.togglePinned(topic));

  Future<void> _removeTopic(AppController controller, String topic) async {
    final language = controller.preferences.appLanguage;
    String t(String key, [Map<String, String>? values]) =>
        AppText.format(language, key, values: values);
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
                title: Text(t('deleteContext')),
                content: Text(t('deleteContextConfirm', {'topic': topic})),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      child: Text(t('cancel'))),
                  FilledButton(
                      onPressed: () => Navigator.pop(dialogContext, true),
                      child: Text(t('delete')))
                ]));
    if (confirmed != true || !mounted) return;
    final preferences = controller.preferences;
    await controller.savePreferences(preferences.copyWith(
        recentTopics:
            preferences.recentTopics.where((t) => t != topic).toList(),
        pinnedTopics:
            preferences.pinnedTopics.where((t) => t != topic).toList(),
        removedTopics: [...preferences.removedTopics, topic]));
  }

  Future<void> _generate(AppController controller) async {
    if (!controller.hasApiKey) {
      setState(() => _error =
          AppText.of(controller.preferences.appLanguage, 'notConfigured'));
      return;
    }
    if (_topic.text.trim().length < 3) {
      setState(
          () => _error = AppText.of(controller.preferences.appLanguage, 'contextTooShort'));
      return;
    }
    setState(() {
      _generating = true;
      _error = null;
    });
    try {
      final lesson = await _lessonService.generate(
          topic: _topic.text,
          apiKey: controller.apiKey!,
          preferences: controller.preferences);
      final topic = _topic.text.trim();
      await controller.savePreferences(controller.preferences
          .withRecentTopic(topic)
          .copyWith(lastTopic: topic));
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => PracticeScreen(
              lesson: lesson,
              preferences: controller.preferences,
              apiKey: controller.apiKey!)));
    } on LessonGenerationException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final p = controller.preferences;
    final progress = controller.progress.rolledTo(DateTime.now());
    String t(String key) => AppText.of(p.appLanguage, key);
    return Scaffold(
        resizeToAvoidBottomInset: false,
        body: DecoratedBox(
          decoration: AppTheme.scaffoldGradient,
          child: SafeArea(child: LayoutBuilder(builder: (context, c) {
            final compact = c.maxHeight < 720;
            return Padding(
                padding: EdgeInsets.fromLTRB(20, compact ? 12 : 20, 20, 16),
                child: SingleChildScrollView(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Image.asset('assets/branding/guolinguo_icon.png',
                            width: compact ? 42 : 50),
                        const SizedBox(width: 10),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Row(children: [
                                const Flexible(
                                    child: Text('Guolinguo',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w700))),
                                if (!compact) ...[
                                  const SizedBox(width: 7),
                                  const Padding(
                                      padding: EdgeInsets.only(top: 5),
                                      child: Text('v${AppInfo.version}',
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: AppColors.mutedInk,
                                              fontWeight: FontWeight.w700)))
                                ]
                              ]),
                              if (!compact)
                                Text(t('tagline'),
                                    style: const TextStyle(color: AppColors.mutedInk))
                            ])),
                        IconButton(
                            tooltip: t('myProgress'),
                            onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                    builder: (_) => const ProgressScreen())),
                            icon: ProgressAvatar(
                                index: progress.avatarIndex,
                                size: compact ? 36 : 40)),
                        IconButton(
                            tooltip: t('settings'),
                            onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                    builder: (_) => const SettingsScreen())),
                            icon: const Icon(Icons.settings_rounded))
                      ]),
                      SizedBox(height: compact ? 7 : 11),
                      _HomeProgressCard(
                        progress: progress,
                        compact: compact,
                        onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const ProgressScreen())),
                      ),
                      SizedBox(height: compact ? 6 : 15),
                      if (!compact) ...[
                        Text(t('aboutPractice'),
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(fontSize: 30)),
                        const SizedBox(height: 9),
                        Text(t('describe'),
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 20),
                      ],
                      Container(
                              width: double.infinity,
                              padding: EdgeInsets.all(compact ? 14 : 18),
                              decoration: AppTheme.card(radius: 28),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(t('practiceContext'),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 18)),
                                    SizedBox(height: compact ? 8 : 12),
                                    TextField(
                                        controller: _topic,
                                        minLines: compact ? 1 : 2,
                                        maxLines: 2,
                                        decoration: InputDecoration(
                                            prefixIcon: const Icon(
                                                Icons.auto_awesome_rounded),
                                            hintText: t('contextHint'),
                                            filled: true,
                                            fillColor: AppColors.fieldFill,
                                            border: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(18),
                                                borderSide: BorderSide.none),
                                            enabledBorder: OutlineInputBorder(
                                                borderRadius: BorderRadius.circular(18),
                                                borderSide: BorderSide.none))),
                                    SizedBox(height: compact ? 8 : 12),
                                    Text(t('suggestedContexts'),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.mutedInk)),
                                    SizedBox(height: compact ? 4 : 6),
                                    Wrap(
                                                spacing: 8,
                                                runSpacing: 8,
                                                children: [
                                          for (final topic in p.allTopics)
                                            _TopicChip(
                                                topic: topic,
                                                pinned: p.pinnedTopics
                                                    .contains(topic),
                                                onTap: () => setState(
                                                    () => _topic.text = topic),
                                                onLongPress: () =>
                                                    _togglePinned(
                                                        controller, topic),
                                                onDelete: () => _removeTopic(
                                                    controller, topic))
                                        ]),
                                    if (_error != null)
                                      Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                              color: AppColors.errorBackground,
                                              borderRadius:
                                                  BorderRadius.circular(14)),
                                          child: Text(_error!,
                                              maxLines: 3,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                  color: AppColors.errorInk))),
                                    if (!compact) ...[
                                      const SizedBox(height: 9),
                                      InkWell(
                                          onTap: () => Navigator.of(context)
                                              .push(MaterialPageRoute(
                                                  builder: (_) =>
                                                      const SettingsScreen())),
                                          child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 11,
                                                      vertical: 8),
                                              decoration: BoxDecoration(
                                                  color:
                                                      AppColors.chipFill,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          13)),
                                              child: Row(children: [
                                                const Icon(
                                                    Icons.settings_rounded,
                                                    size: 19,
                                                    color: AppColors.primary),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                    child: Text(
                                                        '${p.dialogueCount} • ${t(p.dialogueMode == DialogueMode.continuous ? 'continuous' : 'independent')} • ${t(p.difficulty.apiValue)} • ${t(p.sentenceSize.apiValue)}',
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: const TextStyle(
                                                            color: AppColors
                                                                .primaryDark,
                                                            fontWeight:
                                                                FontWeight
                                                                    .w700))),
                                                const Icon(
                                                    Icons.chevron_right_rounded)
                                              ]))),
                                    ],
                                    const SizedBox(height: 9),
                                    SizedBox(
                                        width: double.infinity,
                                        height: 52,
                                        child: FilledButton.icon(
                                            onPressed: _generating
                                                ? null
                                                : () => _generate(controller),
                                            icon: _generating
                                                ? const SizedBox.square(
                                                    dimension: 18,
                                                    child:
                                                        CircularProgressIndicator(
                                                            strokeWidth: 2,
                                                            color:
                                                                Colors.white))
                                                : const Icon(
                                                    Icons.auto_awesome_rounded),
                                            label: Text(_generating
                                                ? t('creating')
                                                : AppText.format(
                                                    p.appLanguage, 'generate',
                                                    count: p.dialogueCount)))),
                                  ])),
                    ])));
          })),
        ));
  }
}

class _HomeProgressCard extends StatelessWidget {
  const _HomeProgressCard({
    required this.progress,
    required this.compact,
    required this.onTap,
  });
  final ProgressState progress;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final phraseProgress =
        progress.todayPhrases / ProgressState.dailyPhraseGoal;
    final timeProgress =
        progress.todayStudySeconds / progress.dailyStudySecondsGoal;
    final value = ((phraseProgress + timeProgress) / 2).clamp(0.0, 1.0);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding:
              EdgeInsets.symmetric(horizontal: 13, vertical: compact ? 9 : 11),
          decoration: BoxDecoration(
            color: progress.dailyGoalCompleted
                ? AppColors.successBackground
                : AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: progress.dailyGoalCompleted
                    ? AppColors.accent
                    : AppColors.cardBorder),
          ),
          child: Row(children: [
            Icon(
              progress.dailyGoalCompleted
                  ? Icons.check_circle_rounded
                  : Icons.track_changes_rounded,
              color: progress.dailyGoalCompleted
                  ? AppColors.accent
                  : AppColors.primary,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(
                      child: Text(
                        progress.dailyGoalCompleted
                            ? AppText.of(AppScope.of(context).preferences.appLanguage, 'todayIntensiveHome')
                            : AppText.format(
                                AppScope.of(context).preferences.appLanguage,
                                'homeProgressLine',
                                values: {
                                  'phrases': '${progress.todayPhrases}',
                                  'goal': '${ProgressState.dailyPhraseGoal}',
                                  'minutes': '${progress.todayStudySeconds ~/ 60}',
                                  'goalMin': '${progress.dailyStudyMinutesGoal}',
                                },
                              ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: AppColors.ink, fontWeight: FontWeight.w800),
                      ),
                    ),
                    Text(AppText.format(AppScope.of(context).preferences.appLanguage, 'streakDaysShort', count: progress.currentStreak),
                        style: const TextStyle(
                            color: AppColors.warning,
                            fontWeight: FontWeight.w900)),
                  ]),
                  const SizedBox(height: 5),
                  LinearProgressIndicator(
                    value: value,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(20),
                    backgroundColor: AppColors.progressTrack,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 5),
            const Icon(Icons.chevron_right_rounded, size: 20),
          ]),
        ),
      ),
    );
  }
}

/// A suggestion balloon. Tapping fills the context field; a long press pins it
/// (filled red) so the history cap never drops it.
class _TopicChip extends StatelessWidget {
  const _TopicChip(
      {required this.topic,
      required this.pinned,
      required this.onTap,
      required this.onLongPress,
      required this.onDelete});
  final String topic;
  final bool pinned;
  final VoidCallback onTap, onLongPress, onDelete;

  // Built by hand rather than with InputChip because neither InputChip nor
  // RawChip exposes onLongPress, which is how pinning is triggered.
  @override
  Widget build(BuildContext context) {
    final foreground = pinned ? Colors.white : AppColors.ink;
    return Material(
        color: Colors.transparent,
        child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            borderRadius: BorderRadius.circular(20),
            child: Tooltip(
                message: pinned
                    ? AppText.of(AppScope.of(context).preferences.appLanguage, 'pinnedHint')
                    : AppText.of(AppScope.of(context).preferences.appLanguage, 'pinHint'),
                child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                    decoration: BoxDecoration(
                        color: pinned ? AppColors.primary : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: pinned
                                ? AppColors.primary
                                : AppColors.outline)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (pinned) ...[
                        const Icon(Icons.push_pin_rounded,
                            size: 15, color: Colors.white),
                        const SizedBox(width: 5)
                      ],
                      Text(topic,
                          style: TextStyle(
                              color: foreground,
                              fontWeight:
                                  pinned ? FontWeight.w800 : FontWeight.w600)),
                      const SizedBox(width: 2),
                      InkWell(
                          onTap: onDelete,
                          customBorder: const CircleBorder(),
                          child: Padding(
                              padding: const EdgeInsets.all(3),
                              child: Icon(Icons.close_rounded,
                                  size: 17,
                                  color: pinned
                                      ? Colors.white70
                                      : AppColors.mutedInk)))
                    ])))));
  }
}
