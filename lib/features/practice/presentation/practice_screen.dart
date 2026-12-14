import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:guolinguo/core/app/app_controller.dart';
import 'package:guolinguo/core/localization/app_strings.dart';
import 'package:guolinguo/core/theme/app_theme.dart';
import 'package:guolinguo/features/practice/domain/exercise.dart';
import 'package:guolinguo/features/practice/domain/lesson.dart';
import 'package:guolinguo/features/practice/domain/practice_preferences.dart';
import 'package:guolinguo/features/practice/domain/speech_evaluation.dart';
import 'package:guolinguo/features/practice/services/lesson_service.dart';
import 'package:guolinguo/features/practice/services/recording_service.dart';
import 'package:guolinguo/features/practice/services/speech_evaluator.dart';
import 'package:guolinguo/features/practice/services/speech_service.dart';
import 'package:guolinguo/features/practice/domain/playback_rate.dart';
import 'package:guolinguo/features/practice/services/voice_service.dart';

enum _PracticePart { question, answer }

class PracticeScreen extends StatefulWidget {
  const PracticeScreen(
      {required this.lesson,
      required this.preferences,
      required this.apiKey,
      this.previousQuestions = const <String>[],
      super.key});
  final Lesson lesson;
  final PracticePreferences preferences;
  final String apiKey;

  /// Questions practiced earlier in this run, carried forward so each
  /// "gerar novas perguntas" keeps producing unseen ones.
  final List<String> previousQuestions;
  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  final SpeechEvaluator _evaluator = const SpeechEvaluator();
  late final VoiceService _voice;
  late final SpeechService _speech;
  final RecordingService _recording = RecordingService();
  final Map<int, SpeechEvaluation> _results = {};
  final Map<int, String> _recognized = {};
  int _index = 0;
  _PracticePart _part = _PracticePart.question;
  bool _initializing = true,
      _speechAvailable = false,
      _voiceReady = false,
      _startingListening = false,
      _listening = false,
      _finalizing = false,
      _preparingAudio = false,
      _summary = false;
  String _liveText = '';
  String? _error;
  DateTime? _startedAt;
  Timer? _secondsTimer;
  int _elapsedSeconds = 0;
  int _wordIndex = -1;
  int? _recordingForKey;
  PlaybackRate? _activeRate;
  Duration _pendingStudyDuration = Duration.zero;
  // Android speech recognition and a second recorder compete for the same
  // microphone on many devices. Giving recognition exclusive access avoids
  // sacrificing the first attempt merely to detect that incompatibility.
  bool _recordingSupported = defaultTargetPlatform != TargetPlatform.android,
      _recordingActive = false;
  bool _generatingNew = false;

  Lesson get lesson => widget.lesson;
  Exercise get dialogue => lesson.exercises[_index];
  Exercise get active =>
      _part == _PracticePart.answer ? dialogue.answerExercise : dialogue;
  bool get isAnswer => _part == _PracticePart.answer;
  int get resultKey => _index * 2 + (isAnswer ? 1 : 0);
  bool get canPrevious => _index > 0 || isAnswer;
  bool get canContinue => _results.containsKey(resultKey);
  String t(String key) => AppText.of(widget.preferences.appLanguage, key);

  @override
  void initState() {
    super.initState();
    _voice =
        VoiceService(preferences: widget.preferences, apiKey: widget.apiKey);
    _speech = SpeechService(
        localeCode: widget.preferences.studyLanguage.localeId,
        onStatus: _onStatus,
        onError: _onError);
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    // These services are independent. Initializing them together makes the
    // microphone available without waiting for the voice engine to warm up.
    await Future.wait([_initializeSpeech(), _initializeVoice()]);
  }

  Future<void> _initializeSpeech() async {
    try {
      final available = await _speech.initialize();
      if (!mounted) return;
      setState(() {
        _speechAvailable = available;
        _initializing = false;
        if (!available) _error = t('speechUnavailable');
      });
    } on Object {
      if (mounted)
        setState(() {
          _initializing = false;
          _error = t('micStartFailed');
        });
    }
  }

  Future<void> _initializeVoice() async {
    try {
      await _voice.initialize();
      if (!mounted) return;
      setState(() => _voiceReady = true);
      _autoPlay();
    } on Object {
      if (mounted && _error == null)
        setState(() => _error = t('audioStartFailed'));
    }
  }

  void _autoPlay() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _voiceReady && !_startingListening && !_listening)
        unawaited(_play(widget.preferences.playbackRate));
    });
  }

  Future<void> _play(PlaybackRate rate) async {
    if (!_voiceReady) return;
    if (_listening) await _cancel();
    setState(() {
      _preparingAudio = true;
      _activeRate = rate;
      _error = null;
    });
    try {
      await _voice.speak(active.text, rate: rate, onWordBoundary: (index) {
        if (mounted) setState(() => _wordIndex = index);
      });
      final listenedMilliseconds =
          (active.expectedDuration.inMilliseconds / rate.multiplier).round();
      _pendingStudyDuration += Duration(milliseconds: listenedMilliseconds);
    } on Object {
      if (mounted) setState(() => _error = t('playbackFailed'));
    } finally {
      if (mounted)
        setState(() {
          _preparingAudio = false;
          _activeRate = null;
        });
    }
  }

  Future<void> _speakWord(String word) async {
    final cleaned = word.replaceAll(
        RegExp(r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$', unicode: true), '');
    if (cleaned.isEmpty || _listening) return;
    try {
      await _voice.speak(cleaned, rate: PlaybackRate.normal);
      _pendingStudyDuration += const Duration(milliseconds: 700);
    } on Object {}
  }

  Future<void> _start() async {
    if (!_speechAvailable || _startingListening || _listening) return;
    await _voice.stop();
    if (!mounted) return;
    setState(() {
      _liveText = '';
      _error = null;
      _startingListening = true;
      _finalizing = false;
      _elapsedSeconds = 0;
    });
    try {
      final ready =
          await _speech.listen(onResult: _onResult, onSoundLevel: (_) {});
      if (!mounted) return;
      if (!ready) {
        await _speech.cancel();
        if (!mounted) return;
        setState(() {
          _startingListening = false;
          _error = 'O microfone não ficou pronto. Tente novamente.';
        });
        return;
      }
      setState(() {
        _startingListening = false;
        _listening = true;
        _startedAt = DateTime.now();
      });
    } on Object {
      _secondsTimer?.cancel();
      if (mounted)
        setState(() {
          _startingListening = false;
          _listening = false;
          _error = 'O microfone não iniciou. Verifique a permissão.';
        });
      return;
    }
    _secondsTimer?.cancel();
    _secondsTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _listening) setState(() => _elapsedSeconds++);
    });
    // Speech recognition claims the microphone first; capturing the raw take
    // is a bonus that some devices refuse to grant concurrently.
    if (_recordingSupported && _listening)
      _recordingActive = await _recording.start();
  }

  void _onResult(String words, bool finalResult) {
    if (!mounted) return;
    setState(() => _liveText = words);
    if (finalResult) unawaited(_finish());
  }

  void _onStatus(String status) {
    final value = status.toLowerCase();
    if (mounted && _listening && (value == 'done' || value == 'notlistening'))
      unawaited(_finish());
  }

  void _onError(String message) {
    _secondsTimer?.cancel();
    if (_recordingActive) {
      _recordingActive = false;
      unawaited(_recording.cancel());
    }
    if (mounted)
      setState(() {
        _startingListening = false;
        _listening = false;
        _finalizing = false;
        _error = message.contains('permission')
            ? 'Permita o acesso ao microfone.'
            : 'Não consegui ouvir. Tente novamente.';
      });
  }

  Future<void> _stop() async {
    if (!_listening) return;
    await _speech.stop();
    await _finish();
  }

  Future<void> _finish() async {
    if (_finalizing || !_listening) return;
    _finalizing = true;
    final duration = DateTime.now().difference(_startedAt ?? DateTime.now());
    if (_speech.isListening) await _speech.stop();
    _secondsTimer?.cancel();
    if (_recordingActive) await _recording.stop();
    if (!mounted) return;
    final recordingKey = _recording.hasRecording ? resultKey : null;
    if (_liveText.trim().isEmpty) {
      _pendingStudyDuration += duration;
      // Nothing recognized while also capturing audio means this device won't
      // share the microphone: drop the capture so recognition keeps working.
      final conflicted = _recordingActive;
      if (conflicted) {
        _recordingSupported = false;
        await _recording.clear();
      }
      _recordingActive = false;
      setState(() {
        _listening = false;
        _finalizing = false;
        _recordingForKey = conflicted ? null : recordingKey;
        _error = 'Não consegui reconhecer a fala. Tente novamente.';
      });
      return;
    }
    _recordingActive = false;
    final evaluation = _evaluator.evaluate(
        exercise: active, recognizedText: _liveText, spokenDuration: duration);
    final studyDuration = _pendingStudyDuration + duration;
    _pendingStudyDuration = Duration.zero;
    final progressFuture = AppScope.of(context).recordPractice(
      recognizedText: _liveText.trim(),
      phraseText: active.text,
      score: evaluation.score,
      studyDuration: studyDuration,
      speakingDuration: duration,
    );
    setState(() {
      _results[resultKey] = evaluation;
      _recognized[resultKey] = _liveText.trim();
      _listening = false;
      _finalizing = false;
      _recordingForKey = recordingKey;
      _error = null;
    });
    final progressUpdate = await progressFuture;
    if (mounted && progressUpdate.goalJustCompleted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
            'Intensiva de hoje concluída! +${progressUpdate.pointsEarned} pontos'),
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  Future<void> _cancel() async {
    if (_speech.isListening || _startingListening) await _speech.cancel();
    _secondsTimer?.cancel();
    if (_recordingActive) {
      _recordingActive = false;
      unawaited(_recording.cancel());
    }
    if (mounted)
      setState(() {
        _startingListening = false;
        _listening = false;
        _finalizing = false;
        _elapsedSeconds = 0;
      });
  }

  Future<void> _playRecording() => _recording.play();

  /// Builds a fresh set of dialogues on the same topic, so finishing a
  /// practice doesn't mean going back to retype the context.
  Future<void> _generateNew() async {
    if (_generatingNew) return;
    setState(() => _generatingNew = true);
    final practiced = <String>[
      ...widget.previousQuestions,
      ...widget.lesson.exercises.map((exercise) => exercise.text)
    ];
    try {
      final lesson = await LessonService().generate(
          topic: widget.lesson.topic,
          apiKey: widget.apiKey,
          preferences: widget.preferences,
          avoid: practiced);
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (_) => PracticeScreen(
              lesson: lesson,
              preferences: widget.preferences,
              apiKey: widget.apiKey,
              previousQuestions: practiced)));
    } on LessonGenerationException catch (error) {
      if (mounted) {
        setState(() => _generatingNew = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } on Object {
      if (mounted) {
        setState(() => _generatingNew = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Não foi possível gerar novas perguntas.')));
      }
    }
  }

  Future<void> _retry() async {
    await _cancel();
    setState(() {
      _results.remove(resultKey);
      _recognized.remove(resultKey);
      if (_recordingForKey == resultKey) _recordingForKey = null;
      _liveText = '';
    });
    await _start();
  }

  Future<void> _previous() async {
    if (!canPrevious) return;
    await _cancel();
    setState(() {
      if (isAnswer) {
        _part = _PracticePart.question;
      } else {
        _index--;
        _part = lesson.exercises[_index].hasAnswer
            ? _PracticePart.answer
            : _PracticePart.question;
      }
      _loadStage();
    });
    _autoPlay();
  }

  void _loadStage() {
    _liveText = _recognized[resultKey] ?? '';
    _error = null;
    _wordIndex = -1;
  }

  void _next() {
    if (!canContinue) return;
    if (!isAnswer && dialogue.hasAnswer) {
      setState(() {
        _part = _PracticePart.answer;
        _loadStage();
      });
      _autoPlay();
      return;
    }
    if (_index == lesson.exercises.length - 1) {
      setState(() => _summary = true);
      return;
    }
    setState(() {
      _index++;
      _part = _PracticePart.question;
      _loadStage();
    });
    _autoPlay();
  }

  @override
  void dispose() {
    _secondsTimer?.cancel();
    unawaited(_speech.cancel());
    unawaited(_voice.dispose());
    unawaited(_recording.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_summary)
      return _Summary(
          lesson: lesson,
          results: _results,
          onRestart: () {
            setState(() {
              _index = 0;
              _part = _PracticePart.question;
              _results.clear();
              _recognized.clear();
              _recordingForKey = null;
              _summary = false;
              _loadStage();
            });
            _autoPlay();
          },
          generating: _generatingNew,
          onGenerateNew: _generateNew,
          onExit: () => Navigator.pop(context));
    final evaluation = _results[resultKey];
    final recognized = _listening ? _liveText : (_recognized[resultKey] ?? '');
    final hasOwnRecording =
        _recordingForKey == resultKey && _recording.hasRecording;
    return Scaffold(
        body: DecoratedBox(
            decoration: const BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFEDEDFE), AppColors.background],
                    stops: [0, .56])),
            child: SafeArea(
                child: Column(children: [
              _Header(
                  topic: lesson.topic,
                  contextText: dialogue.context,
                  current: _index + 1,
                  total: lesson.exercises.length,
                  onBack: () => Navigator.pop(context)),
              Expanded(child: LayoutBuilder(builder: (context, c) {
                final compact = c.maxHeight < 560;
                return Padding(
                    padding: EdgeInsets.fromLTRB(
                        20, compact ? 8 : 12, 20, compact ? 8 : 12),
                    child: Column(children: [
                      Expanded(
                          child: _DialogueCard(
                              exercise: active,
                              part: _part,
                              compact: compact,
                              preparing: _preparingAudio,
                              listening: _listening,
                              recognized: recognized,
                              evaluation: evaluation,
                              activeWordIndex: _wordIndex,
                              activeRate: _activeRate,
                              youSaidLabel: t('youSaid'),
                              questionLabel: t('question'),
                              answerLabel: t('answer'),
                              slowLabel: t('slow'),
                              listenLabel: t('normalSpeed'),
                              slowReplayLabel: t('slowReplay'),
                              onSpeak: (rate) => _play(rate),
                              onSpeakWord: _speakWord,
                              onSlowReplay: () =>
                                  _play(PlaybackRate.wordByWord))),
                      SizedBox(height: compact ? 6 : 9),
                      _Controls(
                          initializing: _initializing,
                          startingListening: _startingListening,
                          speechAvailable: _speechAvailable,
                          listening: _listening,
                          compact: compact,
                          elapsedSeconds: _elapsedSeconds,
                          hasOwnRecording: hasOwnRecording,
                          canPrevious: canPrevious,
                          canContinue: canContinue,
                          isLast:
                              _index == lesson.exercises.length - 1 && isAnswer,
                          previousLabel: t('previous'),
                          nextLabel: t('next'),
                          resultLabel: t('result'),
                          listeningLabel: t('listening'),
                          preparingMicLabel: t('preparingMic'),
                          onPrevious: _previous,
                          onStart: _start,
                          onStop: _stop,
                          onNext: _next,
                          onPlayRecording: _playRecording),
                      SizedBox(height: compact ? 6 : 9),
                      SizedBox(
                          height: compact ? 70 : 82,
                          child: _feedback(evaluation)),
                    ]));
              })),
            ]))));
  }

  Widget _feedback(SpeechEvaluation? evaluation) {
    if (evaluation != null)
      return _Evaluation(evaluation: evaluation, onRetry: _retry);
    if (_error != null)
      return _Status(
          text: _error!, color: AppColors.danger, icon: Icons.error_outline);
    return _Status(
        text: isAnswer
            ? 'Ouça e repita a resposta sugerida.'
            : 'Ouça e repita a pergunta. A resposta só aparecerá ao tocar em Próxima.',
        color: AppColors.primary,
        icon: isAnswer ? Icons.chat_bubble_outline : Icons.help_outline);
  }
}

class _Header extends StatelessWidget {
  const _Header(
      {required this.topic,
      required this.contextText,
      required this.current,
      required this.total,
      required this.onBack});
  final String topic, contextText;
  final int current, total;
  final VoidCallback onBack;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 5, 12, 0),
      child: Row(children: [
        IconButton(
            onPressed: onBack, icon: const Icon(Icons.arrow_back_rounded)),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(topic,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w700))),
            Text('$current/$total',
                style: const TextStyle(
                    fontSize: 16,
                    color: AppColors.primary,
                    fontWeight: FontWeight.w800))
          ]),
          const SizedBox(height: 3),
          Text(contextText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.mutedInk,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          LinearProgressIndicator(
              value: (current - 1) / total,
              minHeight: 5,
              borderRadius: BorderRadius.circular(8))
        ]))
      ]));
}

class _DialogueCard extends StatelessWidget {
  const _DialogueCard(
      {required this.exercise,
      required this.part,
      required this.compact,
      required this.preparing,
      required this.listening,
      required this.recognized,
      required this.evaluation,
      required this.activeWordIndex,
      required this.activeRate,
      required this.youSaidLabel,
      required this.questionLabel,
      required this.answerLabel,
      required this.slowLabel,
      required this.listenLabel,
      required this.slowReplayLabel,
      required this.onSpeak,
      required this.onSpeakWord,
      required this.onSlowReplay});
  final Exercise exercise;
  final _PracticePart part;
  final bool compact, preparing, listening;
  final String recognized,
      youSaidLabel,
      questionLabel,
      answerLabel,
      slowLabel,
      listenLabel,
      slowReplayLabel;
  final int activeWordIndex;
  final PlaybackRate? activeRate;
  final SpeechEvaluation? evaluation;
  final ValueChanged<PlaybackRate> onSpeak;
  final ValueChanged<String> onSpeakWord;
  final VoidCallback onSlowReplay;
  @override
  Widget build(BuildContext context) => Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 14 : 20),
      decoration: AppTheme.card(radius: 26),
      child: Column(children: [
        // Badge and focus share a single line to free vertical space.
        Row(children: [
          Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(20)),
              child: Text(
                  part == _PracticePart.question ? questionLabel : answerLabel,
                  style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700))),
          const SizedBox(width: 9),
          Expanded(
              child: Text(exercise.focus,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: compact ? 13 : 14,
                      color: AppColors.mutedInk,
                      fontWeight: FontWeight.w600)))
        ]),
        SizedBox(height: compact ? 8 : 12),
        // The words and the translation are scaled to the largest size that
        // still fits the space left over, so nothing is ever clipped.
        Expanded(child: LayoutBuilder(builder: (context, constraints) {
          final words = exercise.text
              .split(RegExp(r'\s+'))
              .where((word) => word.isNotEmpty)
              .toList();
          final metrics = _ContentMetrics.fit(
              words: words,
              translation: exercise.translation,
              maxWidth: constraints.maxWidth,
              maxHeight: constraints.maxHeight,
              compact: compact,
              // Honours the phone's font-size setting, which scales every
              // Text in the tree and would otherwise break the measurement.
              textScaler: MediaQuery.textScalerOf(context));
          // Centred when it fits — which the metrics above ensure in all but
          // extreme cases — and scrollable rather than clipped when it can't.
          return SingleChildScrollView(
              child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _WordChips(
                            words: words,
                            activeIndex: activeWordIndex,
                            enabled: !listening && !preparing,
                            metrics: metrics,
                            onTapWord: onSpeakWord),
                        SizedBox(height: metrics.gap),
                        Text(exercise.translation,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: metrics.translationFont,
                                fontWeight: FontWeight.w500,
                                color: AppColors.primaryDark,
                                height: 1.3)),
                      ])));
        })),
        // Always rendered, with its height reserved, so recognizing speech
        // never shifts the buttons below it.
        SizedBox(height: compact ? 6 : 9),
        _RecognizedLine(
            label: youSaidLabel,
            expected: exercise.text,
            recognized: recognized,
            validated: evaluation != null,
            compact: compact),
        SizedBox(height: compact ? 8 : 12),
        _PlaybackButtons(
            compact: compact,
            preparing: preparing,
            activeRate: activeRate,
            slowLabel: slowLabel,
            listenLabel: listenLabel,
            slowReplayLabel: slowReplayLabel,
            onSpeak: onSpeak,
            onSlowReplay: onSlowReplay),
      ]));
}

class _PlaybackButtons extends StatelessWidget {
  const _PlaybackButtons(
      {required this.compact,
      required this.preparing,
      required this.activeRate,
      required this.slowLabel,
      required this.listenLabel,
      required this.slowReplayLabel,
      required this.onSpeak,
      required this.onSlowReplay});
  final bool compact, preparing;
  final PlaybackRate? activeRate;
  final String slowLabel, listenLabel, slowReplayLabel;
  final ValueChanged<PlaybackRate> onSpeak;
  final VoidCallback onSlowReplay;

  @override
  Widget build(BuildContext context) => Column(children: [
        Row(children: [
          Expanded(
              child: _button(PlaybackRate.slow,
                  Icons.play_circle_outline_rounded, slowLabel)),
          SizedBox(width: compact ? 6 : 9),
          Expanded(
              child: _button(
                  PlaybackRate.normal, Icons.volume_up_rounded, listenLabel)),
        ]),
        SizedBox(height: compact ? 6 : 8),
        SizedBox(
            width: double.infinity,
            height: compact ? 44 : 48,
            child: OutlinedButton.icon(
                onPressed: preparing ? null : onSlowReplay,
                style: OutlinedButton.styleFrom(
                    backgroundColor: activeRate == PlaybackRate.wordByWord
                        ? AppColors.primary.withValues(alpha: .12)
                        : null,
                    side: BorderSide(
                        color: activeRate == PlaybackRate.wordByWord
                            ? AppColors.primary
                            : AppColors.outline,
                        width:
                            activeRate == PlaybackRate.wordByWord ? 1.6 : 1)),
                icon: const Icon(Icons.space_bar_rounded),
                label: Text(slowReplayLabel,
                    style: const TextStyle(fontWeight: FontWeight.w800)))),
      ]);

  Widget _button(PlaybackRate rate, IconData icon, String label) {
    final active = activeRate == rate;
    return SizedBox(
        height: compact ? 54 : 60,
        child: OutlinedButton(
            onPressed: preparing ? null : () => onSpeak(rate),
            style: OutlinedButton.styleFrom(
                backgroundColor:
                    active ? AppColors.primary.withValues(alpha: .12) : null,
                side: BorderSide(
                    color: active ? AppColors.primary : AppColors.outline,
                    width: active ? 1.6 : 1),
                padding: EdgeInsets.symmetric(horizontal: compact ? 4 : 8)),
            child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: compact ? 19 : 22),
                  const SizedBox(height: 2),
                  FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(label,
                          maxLines: 1,
                          style: TextStyle(
                              fontSize: compact ? 12 : 13,
                              fontWeight: FontWeight.w800)))
                ])));
  }
}

/// Type sizes for the word chips and the translation, picked by measuring the
/// text so the largest readable size that still fits is used.
class _ContentMetrics {
  const _ContentMetrics(
      {required this.chipFont,
      required this.chipPadH,
      required this.chipPadV,
      required this.spacing,
      required this.translationFont,
      required this.gap});
  final double chipFont, chipPadH, chipPadV, spacing, translationFont, gap;

  static const double borderWidth = 1.4;
  static const double _minScale = .5;

  /// Slack against rounding differences between the measured text and what
  /// the render tree actually lays out.
  static const double _safetyMargin = 8;

  factory _ContentMetrics.fit(
      {required List<String> words,
      required String translation,
      required double maxWidth,
      required double maxHeight,
      required bool compact,
      required TextScaler textScaler}) {
    _ContentMetrics at(double scale) => _ContentMetrics(
        chipFont: (compact ? 17.0 : 20.0) * scale,
        chipPadH: (compact ? 12.0 : 16.0) * scale,
        chipPadV: (compact ? 9.0 : 12.0) * scale,
        spacing: (compact ? 6.0 : 9.0) * scale,
        translationFont: (compact ? 16.0 : 18.0) * scale,
        gap: (compact ? 12.0 : 18.0) * scale);

    for (var scale = 1.0; scale > _minScale; scale -= .04) {
      final candidate = at(scale);
      if (candidate._fits(
          words, translation, maxWidth, maxHeight, textScaler)) {
        return candidate;
      }
    }
    return at(_minScale);
  }

  bool _fits(List<String> words, String translation, double maxWidth,
      double maxHeight, TextScaler textScaler) {
    final chipStyle =
        TextStyle(fontSize: chipFont, fontWeight: FontWeight.w800);
    var rows = 1, lineWidth = 0.0, chipHeight = 0.0;
    for (final word in words) {
      final size = _measure(word, chipStyle, double.infinity, textScaler);
      final width = size.width + chipPadH * 2 + borderWidth * 2;
      // A single chip wider than the card can never fit at this size.
      if (width > maxWidth) return false;
      chipHeight =
          math.max(chipHeight, size.height + chipPadV * 2 + borderWidth * 2);
      if (lineWidth == 0) {
        lineWidth = width;
      } else if (lineWidth + spacing + width <= maxWidth) {
        lineWidth += spacing + width;
      } else {
        rows++;
        lineWidth = width;
      }
    }
    final translationHeight = _measure(
            translation,
            TextStyle(
                fontSize: translationFont,
                fontWeight: FontWeight.w500,
                height: 1.3),
            maxWidth,
            textScaler)
        .height;
    final total =
        rows * chipHeight + (rows - 1) * spacing + gap + translationHeight;
    return total <= maxHeight - _safetyMargin;
  }

  static Size _measure(String text, TextStyle style, double maxWidth,
          TextScaler textScaler) =>
      (TextPainter(
              text: TextSpan(text: text, style: style),
              textDirection: TextDirection.ltr,
              textScaler: textScaler)
            ..layout(maxWidth: maxWidth))
          .size;
}

class _WordChips extends StatelessWidget {
  const _WordChips(
      {required this.words,
      required this.activeIndex,
      required this.enabled,
      required this.metrics,
      required this.onTapWord});
  final List<String> words;
  final int activeIndex;
  final bool enabled;
  final _ContentMetrics metrics;
  final ValueChanged<String> onTapWord;
  @override
  Widget build(BuildContext context) => Wrap(
          alignment: WrapAlignment.center,
          spacing: metrics.spacing,
          runSpacing: metrics.spacing,
          children: [
            for (var i = 0; i < words.length; i++)
              _WordChip(
                  word: words[i],
                  active: i == activeIndex,
                  metrics: metrics,
                  onTap: enabled ? () => onTapWord(words[i]) : null)
          ]);
}

class _WordChip extends StatelessWidget {
  const _WordChip(
      {required this.word,
      required this.active,
      required this.metrics,
      required this.onTap});
  final String word;
  final bool active;
  final _ContentMetrics metrics;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
      color: Colors.transparent,
      child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: EdgeInsets.symmetric(
                  horizontal: metrics.chipPadH, vertical: metrics.chipPadV),
              decoration: BoxDecoration(
                  color: active ? AppColors.primary : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: active ? AppColors.primary : AppColors.outline,
                      width: _ContentMetrics.borderWidth),
                  boxShadow: active
                      ? [
                          BoxShadow(
                              color: AppColors.primary.withValues(alpha: .35),
                              blurRadius: 12,
                              spreadRadius: 1)
                        ]
                      : null),
              child: Text(word,
                  style: TextStyle(
                      fontSize: metrics.chipFont,
                      fontWeight: FontWeight.w800,
                      color: active ? Colors.white : AppColors.ink)))));
}

class _HighlightedRecognized extends StatelessWidget {
  const _HighlightedRecognized(
      {required this.label,
      required this.expected,
      required this.recognized,
      required this.validated,
      required this.fontSize});
  final String label, expected, recognized;
  final bool validated;
  final double fontSize;
  String keyOf(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
  @override
  Widget build(BuildContext context) {
    final expectedWords = expected
        .split(RegExp(r'\s+'))
        .map(keyOf)
        .where((w) => w.isNotEmpty)
        .toList();
    final used = List<bool>.filled(expectedWords.length, false);
    final spans = <TextSpan>[
      TextSpan(
          text: '$label ',
          style:
              TextStyle(color: AppColors.mutedInk, fontWeight: FontWeight.w600))
    ];
    if (recognized.trim().isEmpty) {
      spans.add(TextSpan(
          text: '—',
          style: TextStyle(color: AppColors.mutedInk.withValues(alpha: .5))));
    }
    for (final raw in recognized.split(RegExp(r'\s+'))) {
      final key = keyOf(raw);
      var correct = false;
      if (validated && key.isNotEmpty) {
        for (var i = 0; i < expectedWords.length; i++) {
          if (!used[i] && expectedWords[i] == key) {
            used[i] = true;
            correct = true;
            break;
          }
        }
      }
      spans.add(TextSpan(
          text: '$raw ',
          style: TextStyle(
              color: correct ? const Color(0xFF2563EB) : AppColors.ink,
              fontWeight: correct ? FontWeight.w900 : FontWeight.normal)));
    }
    return Text.rich(TextSpan(children: spans),
        style: TextStyle(fontSize: fontSize, height: 1.3),
        maxLines: 2,
        overflow: TextOverflow.ellipsis);
  }
}

/// Keeps the recognized speech on two reserved lines — no box, no background —
/// so it never pushes the buttons below it when the text arrives.
class _RecognizedLine extends StatelessWidget {
  const _RecognizedLine(
      {required this.label,
      required this.expected,
      required this.recognized,
      required this.validated,
      required this.compact});
  final String label, expected, recognized;
  final bool validated, compact;
  @override
  Widget build(BuildContext context) {
    final fontSize = compact ? 12.5 : 13.5;
    return SizedBox(
        width: double.infinity,
        height: fontSize * 1.3 * 2,
        child: _HighlightedRecognized(
            label: label,
            expected: expected,
            recognized: recognized,
            validated: validated,
            fontSize: fontSize));
  }
}

class _Controls extends StatelessWidget {
  const _Controls(
      {required this.initializing,
      required this.startingListening,
      required this.speechAvailable,
      required this.listening,
      required this.compact,
      required this.elapsedSeconds,
      required this.hasOwnRecording,
      required this.canPrevious,
      required this.canContinue,
      required this.isLast,
      required this.previousLabel,
      required this.nextLabel,
      required this.resultLabel,
      required this.listeningLabel,
      required this.preparingMicLabel,
      required this.onPrevious,
      required this.onStart,
      required this.onStop,
      required this.onNext,
      required this.onPlayRecording});
  final bool initializing,
      startingListening,
      speechAvailable,
      listening,
      compact,
      hasOwnRecording,
      canPrevious,
      canContinue,
      isLast;
  final int elapsedSeconds;
  final String previousLabel,
      nextLabel,
      resultLabel,
      listeningLabel,
      preparingMicLabel;
  final VoidCallback onPrevious, onStart, onStop, onNext, onPlayRecording;
  @override
  Widget build(BuildContext context) =>
      Column(mainAxisSize: MainAxisSize.min, children: [
        // Height is always reserved and the speaker sits in its own column
        // above "Próxima", so neither ever moves as the state changes.
        SizedBox(
            height: compact ? 40 : 44,
            child: Stack(children: [
              Row(children: [
                const Expanded(child: SizedBox()),
                SizedBox(width: compact ? 8 : 12),
                SizedBox(width: compact ? 84 : 94),
                SizedBox(width: compact ? 8 : 12),
                Expanded(
                    child: Center(
                        child: Opacity(
                            opacity: hasOwnRecording ? 1 : .35,
                            child: SizedBox(
                                width: 38,
                                height: 38,
                                child: IconButton.filledTonal(
                                    padding: EdgeInsets.zero,
                                    onPressed: hasOwnRecording
                                        ? onPlayRecording
                                        : null,
                                    // Distinct from the "Ouvir" speaker: this
                                    // one plays the user's own voice.
                                    icon: const Icon(
                                        Icons.record_voice_over_rounded,
                                        size: 19))))))
              ]),
              if (startingListening || listening)
                Center(
                    child: Text(
                        startingListening
                            ? preparingMicLabel
                            : '$listeningLabel ${elapsedSeconds}s',
                        style: const TextStyle(
                            color: AppColors.danger,
                            fontWeight: FontWeight.w800,
                            fontSize: 15)))
            ])),
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
              child: SizedBox(
                  height: compact ? 58 : 64,
                  child: OutlinedButton.icon(
                      onPressed: canPrevious ? onPrevious : null,
                      style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 4)),
                      icon: Icon(Icons.chevron_left_rounded,
                          size: 18),
                      label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(previousLabel,
                              maxLines: 1,
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700)))))),
          SizedBox(width: compact ? 8 : 12),
          SizedBox(
              width: compact ? 84 : 94,
              height: compact ? 84 : 94,
              child: FilledButton(
                  onPressed:
                      initializing || startingListening || !speechAvailable
                          ? null
                          : (listening ? onStop : onStart),
                  style: FilledButton.styleFrom(
                      shape: const CircleBorder(), padding: EdgeInsets.zero),
                  child: initializing || startingListening
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : listening
                          ? Container(
                              width: compact ? 22 : 26,
                              height: compact ? 22 : 26,
                              decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(6)))
                          : Icon(Icons.mic_rounded, size: compact ? 38 : 44))),
          SizedBox(width: compact ? 8 : 12),
          Expanded(
              child: SizedBox(
                  height: compact ? 58 : 64,
                  child: FilledButton.icon(
                      onPressed: canContinue ? onNext : null,
                      style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 4)),
                      icon: Icon(
                          isLast
                              ? Icons.flag_rounded
                              : Icons.chevron_right_rounded,
                          size: 18),
                      label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(isLast ? resultLabel : nextLabel,
                              maxLines: 1,
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700)))))),
        ])
      ]);
}

class _Evaluation extends StatelessWidget {
  const _Evaluation({required this.evaluation, required this.onRetry});
  final SpeechEvaluation evaluation;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    final color = evaluation.score >= 80
        ? AppColors.accent
        : evaluation.score >= 60
            ? AppColors.primary
            : AppColors.danger;
    return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
            color: color.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(17)),
        child: Row(children: [
          CircleAvatar(
              backgroundColor: color,
              foregroundColor: Colors.white,
              child: Text('${evaluation.score}',
                  style: const TextStyle(fontWeight: FontWeight.w900))),
          const SizedBox(width: 10),
          Expanded(
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(evaluation.label,
                    style:
                        TextStyle(color: color, fontWeight: FontWeight.w900)),
                Text(evaluation.guidance,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall)
              ])),
          TextButton(onPressed: onRetry, child: const Text('Repetir'))
        ]));
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.text, required this.color, required this.icon});
  final String text;
  final Color color;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      decoration: BoxDecoration(
          color: color.withValues(alpha: .09),
          borderRadius: BorderRadius.circular(17)),
      child: Row(children: [
        Icon(icon, color: color),
        const SizedBox(width: 9),
        Expanded(
            child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis))
      ]));
}

class _Summary extends StatelessWidget {
  const _Summary(
      {required this.lesson,
      required this.results,
      required this.generating,
      required this.onGenerateNew,
      required this.onRestart,
      required this.onExit});
  final Lesson lesson;
  final Map<int, SpeechEvaluation> results;
  final bool generating;
  final VoidCallback onGenerateNew, onRestart, onExit;
  @override
  Widget build(BuildContext context) {
    final average = results.isEmpty
        ? 0
        : (results.values.fold<int>(0, (sum, item) => sum + item.score) /
                results.length)
            .round();
    return Scaffold(
        body: SafeArea(
            child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(children: [
                  const Spacer(),
                  const Icon(Icons.emoji_events_rounded,
                      size: 76, color: AppColors.primary),
                  const SizedBox(height: 14),
                  Text('Prática concluída!',
                      style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 7),
                  Text(lesson.topic, textAlign: TextAlign.center),
                  const SizedBox(height: 24),
                  Row(children: [
                    Expanded(child: _Metric(value: '$average', label: 'Média')),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _Metric(
                            value: '${lesson.exercises.length}',
                            label: 'Diálogos')),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _Metric(
                            value: '${results.length}', label: 'Repetições'))
                  ]),
                  const Spacer(),
                  // New dialogues on the same topic, without going back to
                  // retype the context.
                  SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                          onPressed: generating ? null : onGenerateNew,
                          icon: generating
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.auto_awesome_rounded),
                          label: Text(generating
                              ? 'Criando...'
                              : 'Gerar novas perguntas'))),
                  const SizedBox(height: 10),
                  SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                          onPressed: generating ? null : onRestart,
                          child: const Text('Recomeçar'))),
                  TextButton(
                      onPressed: generating ? null : onExit,
                      child: const Text('Escolher outro contexto'))
                ]))));
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label});
  final String value, label;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(18)),
      child: Column(children: [
        Text(value,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w900)),
        Text(label, style: Theme.of(context).textTheme.bodySmall)
      ]));
}
