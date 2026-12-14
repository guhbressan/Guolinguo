import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:guolinguo/core/app/app_controller.dart';
import 'package:guolinguo/core/localization/app_strings.dart';
import 'package:guolinguo/core/theme/app_theme.dart';
import 'package:guolinguo/features/progress/domain/progress_state.dart';
import 'package:guolinguo/features/progress/presentation/progress_avatar.dart';


String _t(BuildContext context, String key, [Map<String, String>? values]) {
  final language = AppScope.of(context).preferences.appLanguage;
  final parsed = int.tryParse(values?['count'] ?? '');
  return AppText.format(language, key, count: parsed, values: values);
}

String _unit(BuildContext context, int count) =>
    _t(context, count == 1 ? 'minute' : 'minutes');

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  Future<void> _editProfile(
      BuildContext context, AppController controller) async {
    final name = TextEditingController(text: controller.progress.displayName);
    var avatar = controller.progress.avatarIndex;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(_t(context, 'editProfile')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: name,
                maxLength: 24,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: _t(context, 'publicName'),
                  helperText: _t(context, 'nameLengthHint'),
                ),
              ),
              const SizedBox(height: 12),
              Text(_t(context, 'chooseAvatar'),
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (var index = 0;
                      index < ProgressAvatar.icons.length;
                      index++)
                    InkWell(
                      onTap: () => setDialogState(() => avatar = index),
                      customBorder: const CircleBorder(),
                      child: ProgressAvatar(
                        index: index,
                        size: 48,
                        selected: avatar == index,
                      ),
                    ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(_t(context, 'cancel')),
            ),
            FilledButton(
              onPressed: () {
                final value = name.text.trim();
                if (value.length < 3) return;
                Navigator.pop(dialogContext, true);
              },
              child: Text(_t(context, 'saveShort')),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      await controller.updateProgressProfile(
        name: name.text,
        avatarIndex: avatar,
      );
    }
    name.dispose();
  }

  Future<void> _editDailyGoal(
      BuildContext context, AppController controller) async {
    var minutes = '${controller.progress.dailyStudyMinutesGoal}';
    String? error;
    final selected = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          return AlertDialog(
            title: Text(_t(context, 'dailyStudyGoal')),
            content: TextFormField(
              initialValue: minutes,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (value) => setDialogState(() {
                minutes = value;
                error = null;
              }),
              decoration: InputDecoration(
                labelText: _t(context, 'minutesPerDay'),
                helperText: _t(context, 'dailyMinutesHint'),
                errorText: error,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(_t(context, 'cancel')),
              ),
              FilledButton(
                onPressed: () {
                  final value = int.tryParse(minutes);
                  final isValid = value != null &&
                      value >= ProgressState.minimumDailyStudyMinutesGoal &&
                      value <= ProgressState.maximumDailyStudyMinutesGoal;
                  if (!isValid) {
                    setDialogState(() {
                      error = _t(context, 'dailyMinutesError');
                    });
                    return;
                  }
                  Navigator.pop(dialogContext, value);
                },
                child: Text(_t(context, 'saveShort')),
              ),
            ],
          );
        },
      ),
    );
    if (selected != null) {
      await controller.updateDailyStudyMinutesGoal(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final progress = controller.progress.rolledTo(DateTime.now());
    return Scaffold(
      appBar: AppBar(
        title: Text(_t(context, 'myProgress')),
        backgroundColor: Colors.transparent,
      ),
      body: DecoratedBox(
        decoration: AppTheme.scaffoldGradient,
        child: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              _ProfileCard(
                progress: progress,
                onEdit: () => _editProfile(context, controller),
              ),
              const SizedBox(height: 16),
              _DailyGoalCard(
                progress: progress,
                onEditGoal: () => _editDailyGoal(context, controller),
              ),
              const SizedBox(height: 16),
              _StreakCard(progress: progress),
              const SizedBox(height: 14),
              Text(_t(context, 'generalStats'),
                  style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 19,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              LayoutBuilder(builder: (context, constraints) {
                final width = (constraints.maxWidth - 10) / 2;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _MetricCard(
                        width: width,
                        icon: Icons.stars_rounded,
                        value: '${progress.totalPoints}',
                        label: _t(context, 'points')),
                    _MetricCard(
                        width: width,
                        icon: Icons.text_fields_rounded,
                        value: '${progress.totalWords}',
                        label: _t(context, 'spokenWords')),
                    _MetricCard(
                        width: width,
                        icon: Icons.chat_bubble_rounded,
                        value: '${progress.totalPhrases}',
                        label: _t(context, 'practicedPhrases')),
                    _MetricCard(
                        width: width,
                        icon: Icons.timer_rounded,
                        value: _duration(progress.totalStudySeconds),
                        label: _t(context, 'studyTime')),
                    _MetricCard(
                        width: width,
                        icon: Icons.mic_rounded,
                        value: _duration(progress.totalSpeakingSeconds),
                        label: _t(context, 'speakingTime')),
                    _MetricCard(
                        width: width,
                        icon: Icons.insights_rounded,
                        value: progress.scoreCount == 0
                            ? '—'
                            : '${progress.averageScore.round()}%',
                        label: _t(context, 'speechAverage')),
                    _MetricCard(
                        width: width,
                        icon: Icons.calendar_month_rounded,
                        value: '${progress.completedDays.length}',
                        label: _t(context, 'completedDaysLabel')),
                    _MetricCard(
                        width: width,
                        icon: Icons.new_releases_rounded,
                        value: '${progress.practicedPhraseKeys.length}',
                        label: _t(context, 'newPhrases')),
                  ],
                );
              }),
              const SizedBox(height: 16),
              Text(
                _t(context, 'streakRule', {
                  'count': '${progress.dailyStudyMinutesGoal}',
                  'unit': _unit(context, progress.dailyStudyMinutesGoal),
                }),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.mutedInk, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _duration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    if (hours > 0) return '${hours}h ${minutes}min';
    if (minutes > 0) return '${minutes}min';
    return '${seconds}s';
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.progress, required this.onEdit});
  final ProgressState progress;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: AppTheme.card(),
        child: Row(
          children: [
            ProgressAvatar(index: progress.avatarIndex, size: 64),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(progress.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 20,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(_t(context, 'localProfile'),
                      style: const TextStyle(color: AppColors.mutedInk)),
                ],
              ),
            ),
            IconButton(
              tooltip: _t(context, 'editProfile'),
              onPressed: onEdit,
              icon: const Icon(Icons.edit_rounded),
            ),
          ],
        ),
      );
}

class _DailyGoalCard extends StatelessWidget {
  const _DailyGoalCard({required this.progress, required this.onEditGoal});
  final ProgressState progress;
  final VoidCallback onEditGoal;

  @override
  Widget build(BuildContext context) {
    final phraseProgress = math.min(
      1.0,
      progress.todayPhrases / ProgressState.dailyPhraseGoal,
    );
    final timeProgress = math.min(
      1.0,
      progress.todayStudySeconds / progress.dailyStudySecondsGoal,
    );
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: progress.dailyGoalCompleted
            ? AppColors.successBackground
            : AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: progress.dailyGoalCompleted
              ? AppColors.accent
              : AppColors.cardBorder,
        ),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(
              progress.dailyGoalCompleted
                  ? Icons.check_circle_rounded
                  : Icons.track_changes_rounded,
              color: progress.dailyGoalCompleted
                  ? AppColors.accent
                  : AppColors.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                progress.dailyGoalCompleted
                    ? _t(context, 'todayIntensiveDone')
                    : _t(context, 'todayIntensive'),
                style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w700),
              ),
            ),
            Text(_t(context, 'pointsAbbrev', {'count': '${progress.todayPoints}'}),
                style: const TextStyle(
                    color: AppColors.primaryDark, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 14),
          _GoalLine(
            label: _t(context, 'phrasesProgress', {
              'current': '${progress.todayPhrases}',
              'goal': '${ProgressState.dailyPhraseGoal}',
            }),
            value: phraseProgress,
          ),
          const SizedBox(height: 11),
          _GoalLine(
            label: _t(context, 'minutesProgress', {
              'current': '${progress.todayStudySeconds ~/ 60}',
              'goal': '${progress.dailyStudyMinutesGoal}',
              'unit': _unit(context, progress.dailyStudyMinutesGoal),
            }),
            value: timeProgress,
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onEditGoal,
              icon: const Icon(Icons.tune_rounded, size: 18),
              label: Text(_t(context, 'changeGoal')),
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalLine extends StatelessWidget {
  const _GoalLine({required this.label, required this.value});
  final String label;
  final double value;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          LinearProgressIndicator(
            value: value,
            minHeight: 9,
            borderRadius: BorderRadius.circular(20),
            backgroundColor: AppColors.progressTrack,
          ),
        ],
      );
}

class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.progress});
  final ProgressState progress;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final days = <DateTime>[
      for (var offset = 6; offset >= 0; offset--)
        DateTime(today.year, today.month, today.day - offset)
    ];
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.streakBackground,
        borderRadius: BorderRadius.circular(24),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        children: [
          Row(children: [
            const Icon(Icons.local_fire_department_rounded,
                size: 34, color: AppColors.warning),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_t(context, 'streakDays', {'count': '${progress.currentStreak}'}),
                      style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 18,
                          fontWeight: FontWeight.w700)),
                  Text(_t(context, 'bestStreak', {'count': '${progress.bestStreak}'}),
                      style: const TextStyle(color: AppColors.mutedInk)),
                ],
              ),
            ),
            Chip(
              avatar: const Icon(Icons.shield_rounded, size: 17),
              label: Text('${progress.streakFreezes}/1'),
            ),
          ]),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final day in days)
                _DayMarker(
                  day: day,
                  completed: progress.completedDays
                      .contains(ProgressState.dayKey(day)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayMarker extends StatelessWidget {
  const _DayMarker({required this.day, required this.completed});
  final DateTime day;
  final bool completed;

  static const _weekdayKeys = <String>[
    'weekdayMon',
    'weekdayTue',
    'weekdayWed',
    'weekdayThu',
    'weekdayFri',
    'weekdaySat',
    'weekdaySun',
  ];

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(_t(context, _weekdayKeys[day.weekday - 1]),
              style: const TextStyle(
                  color: AppColors.mutedInk, fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          CircleAvatar(
            radius: 16,
            backgroundColor:
                completed ? AppColors.warning : AppColors.streakMuted,
            child: completed
                ? const Icon(Icons.check_rounded, color: Colors.white, size: 19)
                : Text('${day.day}',
                    style: const TextStyle(
                        color: AppColors.mutedInk,
                        fontSize: 11,
                        fontWeight: FontWeight.w800)),
          ),
        ],
      );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.width,
    required this.icon,
    required this.value,
    required this.label,
  });
  final double width;
  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          boxShadow: AppTheme.cardShadow,
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.chipFill,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: AppColors.primary, size: 21),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 18,
                          fontWeight: FontWeight.w700)),
                  Text(label,
                      maxLines: 2,
                      style: const TextStyle(
                          color: AppColors.mutedInk, fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
      );
}
