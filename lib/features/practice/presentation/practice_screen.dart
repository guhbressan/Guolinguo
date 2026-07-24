import 'dart:async';

import 'package:flutter/material.dart';
import 'package:guolinguo/core/theme/app_theme.dart';
import 'package:guolinguo/features/practice/domain/exercise.dart';
import 'package:guolinguo/features/practice/domain/lesson.dart';
import 'package:guolinguo/features/practice/domain/speech_evaluation.dart';
import 'package:guolinguo/features/practice/services/lesson_service.dart';
import 'package:guolinguo/features/practice/services/speech_evaluator.dart';
import 'package:guolinguo/features/practice/services/speech_service.dart';
import 'package:guolinguo/features/practice/services/voice_service.dart';

class PracticeScreen extends StatefulWidget {
  const PracticeScreen({required this.lesson, super.key});

  final Lesson lesson;

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  final SpeechEvaluator _evaluator = const SpeechEvaluator();
  final LessonService _lessonService = LessonService();
  final VoiceService _voice = VoiceService();
  late final SpeechService _speech;
  final Map<int, SpeechEvaluation> _results = <int, SpeechEvaluation>{};
  final Set<int> _reviewItems = <int>{};

  late Lesson _lesson;
  int _index = 0;
  bool _speechAvailable = false;
  bool _voiceReady = false;
  bool _initializing = true;
  bool _isListening = false;
  bool _isFinalizing = false;
  bool _isPreparingAudio = false;
  bool _showSummary = false;
  bool _isGeneratingTopic = false;
  String _recognizedText = '';
  String? _errorMessage;
  String? _generatingTopic;
  String? _autoPlayedExerciseKey;
  int _generationToken = 0;
  SpeechEvaluation? _evaluation;
  DateTime? _startedAt;
  double _soundLevel = 0;

  Exercise get _exercise => _lesson.exercises[_index];

  @override
  void initState() {
    super.initState();
    _lesson = widget.lesson;
    _speech = SpeechService(onStatus: _onSpeechStatus, onError: _onSpeechError);
    unawaited(_initializeServices());
  }

  Future<void> _initializeServices() async {
    try {
      await _voice.initialize();
      final bool available = await _speech.initialize();
      if (!mounted) return;
      setState(() {
        _voiceReady = true;
        _speechAvailable = available;
        _initializing = false;
      });
      _queueAutoPlay();
    } on Object {
      if (!mounted) return;
      setState(() {
        _speechAvailable = false;
        _initializing = false;
        _errorMessage =
            'Não foi possível iniciar o áudio. Verifique as permissões.';
      });
    }
  }

  Future<void> _playModel({required bool slowly}) async {
    if (_isListening) await _cancelAttempt();
    if (!_voiceReady) return;
    setState(() {
      _errorMessage = null;
      _isPreparingAudio = true;
    });
    try {
      await _voice.speak(_exercise.text, slowly: slowly);
    } on Object {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Não foi possível reproduzir o áudio. Tente novamente.';
      });
    } finally {
      if (mounted) setState(() => _isPreparingAudio = false);
    }
  }

  void _queueAutoPlay() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_voiceReady || _isListening || _showSummary) return;
      final String exerciseKey = '${_lesson.id}:$_index';
      if (_autoPlayedExerciseKey == exerciseKey) return;
      _autoPlayedExerciseKey = exerciseKey;
      unawaited(_playModel(slowly: false));
    });
  }

  Future<void> _chooseTopic() async {
    final String? topic = await showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) => const _TopicSearchDialog(),
    );
    if (topic == null || !mounted) return;
    await _generateTopic(topic);
  }

  Future<void> _generateTopic(String topic) async {
    await _cancelAttempt();
    await _voice.stop();
    final int token = ++_generationToken;
    setState(() {
      _isGeneratingTopic = true;
      _generatingTopic = topic;
      _errorMessage = null;
    });

    try {
      final Lesson lesson = await _lessonService.generate(
        topic: topic,
        exerciseCount: 100,
      );
      if (!mounted || token != _generationToken) return;
      setState(() {
        _lesson = lesson;
        _index = 0;
        _results.clear();
        _reviewItems.clear();
        _recognizedText = '';
        _evaluation = null;
        _errorMessage = null;
        _showSummary = false;
        _isGeneratingTopic = false;
        _generatingTopic = null;
        _autoPlayedExerciseKey = null;
      });
      _queueAutoPlay();
    } on LessonGenerationException catch (error) {
      if (!mounted || token != _generationToken) return;
      setState(() {
        _isGeneratingTopic = false;
        _generatingTopic = null;
      });
      _showGenerationError(error.message);
    }
  }

  void _cancelTopicGeneration() {
    _generationToken += 1;
    setState(() {
      _isGeneratingTopic = false;
      _generatingTopic = null;
    });
  }

  void _showGenerationError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(label: 'Tentar', onPressed: _chooseTopic),
      ),
    );
  }

  Future<void> _startAttempt() async {
    if (!_speechAvailable || _isListening) return;
    await _voice.stop();
    setState(() {
      _recognizedText = '';
      _evaluation = null;
      _errorMessage = null;
      _isListening = true;
      _isFinalizing = false;
      _startedAt = DateTime.now();
      _soundLevel = 0;
    });

    try {
      await _speech.listen(
        onResult: _onSpeechResult,
        onSoundLevel: (double level) {
          if (!mounted || !_isListening) return;
          setState(() => _soundLevel = level);
        },
      );
    } on Object {
      if (!mounted) return;
      setState(() {
        _isListening = false;
        _errorMessage =
            'O microfone não iniciou. Confirme a permissão e tente novamente.';
      });
    }
  }

  void _onSpeechResult(String words, bool isFinal) {
    if (!mounted) return;
    setState(() => _recognizedText = words);
    if (isFinal) unawaited(_finishAttempt());
  }

  void _onSpeechStatus(String status) {
    if (!mounted) return;
    final String normalized = status.toLowerCase();
    if (_isListening &&
        (normalized == 'done' || normalized == 'notlistening')) {
      unawaited(_finishAttempt());
    }
  }

  void _onSpeechError(String message) {
    if (!mounted) return;
    setState(() {
      _isListening = false;
      _isFinalizing = false;
      _errorMessage = _friendlySpeechError(message);
    });
  }

  String _friendlySpeechError(String message) {
    if (message.contains('permission')) {
      return 'Permita o acesso ao microfone nas configurações do celular.';
    }
    if (message.contains('no_match') || message.contains('speech_timeout')) {
      return 'Não consegui ouvir a frase. Tente novamente mais perto do microfone.';
    }
    if (message.contains('network')) {
      return 'O reconhecimento de voz está sem conexão. Tente novamente.';
    }
    return 'O reconhecimento de voz falhou. Tente novamente.';
  }

  Future<void> _stopAttempt() async {
    if (!_isListening) return;
    await _speech.stop();
    await _finishAttempt();
  }

  Future<void> _finishAttempt() async {
    if (_isFinalizing || !_isListening) return;
    _isFinalizing = true;
    final DateTime startedAt = _startedAt ?? DateTime.now();
    final Duration duration = DateTime.now().difference(startedAt);

    if (_speech.isListening) await _speech.stop();
    if (!mounted) return;

    if (_recognizedText.trim().isEmpty) {
      setState(() {
        _isListening = false;
        _isFinalizing = false;
        _errorMessage =
            'Não consegui reconhecer a frase. Ouça novamente e repita com clareza.';
      });
      return;
    }

    final SpeechEvaluation evaluation = _evaluator.evaluate(
      exercise: _exercise,
      recognizedText: _recognizedText,
      spokenDuration: duration,
    );
    _results[_index] = evaluation;
    if (evaluation.shouldReview) {
      _reviewItems.add(_index);
    } else {
      _reviewItems.remove(_index);
    }

    setState(() {
      _evaluation = evaluation;
      _isListening = false;
      _isFinalizing = false;
      _soundLevel = 0;
    });
  }

  Future<void> _cancelAttempt() async {
    if (_speech.isListening) await _speech.cancel();
    if (!mounted) return;
    setState(() {
      _isListening = false;
      _isFinalizing = false;
      _soundLevel = 0;
    });
  }

  Future<void> _tryAgain() async {
    await _cancelAttempt();
    await _startAttempt();
  }

  void _continue() {
    if (_index == _lesson.exercises.length - 1) {
      setState(() => _showSummary = true);
      return;
    }
    setState(() {
      _index += 1;
      _recognizedText = '';
      _evaluation = null;
      _errorMessage = null;
      _soundLevel = 0;
    });
    _queueAutoPlay();
  }

  void _restartLesson() {
    setState(() {
      _index = 0;
      _results.clear();
      _reviewItems.clear();
      _recognizedText = '';
      _evaluation = null;
      _errorMessage = null;
      _showSummary = false;
      _autoPlayedExerciseKey = null;
    });
    _queueAutoPlay();
  }

  void _practiceReview() {
    if (_reviewItems.isEmpty) {
      _restartLesson();
      return;
    }
    final int firstReview = _reviewItems.reduce(
      (int first, int second) => first < second ? first : second,
    );
    setState(() {
      _index = firstReview;
      _recognizedText = '';
      _evaluation = null;
      _errorMessage = null;
      _showSummary = false;
      _autoPlayedExerciseKey = null;
    });
    _queueAutoPlay();
  }

  @override
  void dispose() {
    unawaited(_speech.cancel());
    unawaited(_voice.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isGeneratingTopic) {
      return _TopicLoadingView(
        topic: _generatingTopic ?? '',
        onCancel: _cancelTopicGeneration,
      );
    }

    if (_showSummary) {
      return _SummaryView(
        lesson: _lesson,
        results: _results,
        reviewItems: _reviewItems,
        onRestart: _restartLesson,
        onReview: _practiceReview,
        onNewTopic: _chooseTopic,
      );
    }

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xFFEDEDFE), AppColors.background],
            stops: <double>[0, 0.42],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: <Widget>[
              _Header(
                current: _index + 1,
                total: _lesson.exercises.length,
                topic: _lesson.topic,
                onChooseTopic: _chooseTopic,
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                  child: Column(
                    children: <Widget>[
                      _ExerciseCard(
                        exercise: _exercise,
                        usesAiVoice: _voice.hasAiVoice,
                        isPreparingAudio: _isPreparingAudio,
                        onPlayNormal: () => _playModel(slowly: false),
                        onPlaySlow: () => _playModel(slowly: true),
                      ),
                      const SizedBox(height: 18),
                      _MicrophonePanel(
                        initializing: _initializing,
                        speechAvailable: _speechAvailable,
                        isListening: _isListening,
                        soundLevel: _soundLevel,
                        recognizedText: _recognizedText,
                        errorMessage: _errorMessage,
                        onStart: _startAttempt,
                        onStop: _stopAttempt,
                      ),
                      if (_evaluation case final SpeechEvaluation evaluation)
                        Padding(
                          padding: const EdgeInsets.only(top: 18),
                          child: _EvaluationCard(evaluation: evaluation),
                        ),
                      const SizedBox(height: 18),
                      if (_evaluation != null)
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _tryAgain,
                                icon: const Icon(Icons.replay_rounded),
                                label: const Text('Tentar novamente'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: _continue,
                                icon: const Icon(Icons.arrow_forward_rounded),
                                label: Text(
                                  _index == _lesson.exercises.length - 1
                                      ? 'Ver resultado'
                                      : 'Continuar',
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopicSearchDialog extends StatefulWidget {
  const _TopicSearchDialog();

  @override
  State<_TopicSearchDialog> createState() => _TopicSearchDialogState();
}

class _TopicSearchDialogState extends State<_TopicSearchDialog> {
  final TextEditingController _controller = TextEditingController();

  bool get _isValid => _controller.text.trim().length >= 3;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_isValid) return;
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'Criar prática por tema',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.headlineMedium?.copyWith(fontSize: 26),
            ),
            const SizedBox(height: 10),
            const Text(
              'Digite o assunto que você quer praticar.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.mutedInk, fontSize: 16),
            ),
            const SizedBox(height: 22),
            TextField(
              controller: _controller,
              autofocus: true,
              maxLength: 80,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                hintText: 'Ex.: entrevista de emprego',
                counterText: '',
                prefixIcon: const Icon(Icons.search_rounded, size: 28),
                filled: true,
                fillColor: const Color(0xFFF9F9FF),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: const BorderSide(color: Color(0xFFD5D4FA)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: const BorderSide(color: Color(0xFFD5D4FA)),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _isValid ? _submit : null,
                icon: const Icon(Icons.auto_awesome_rounded),
                label: const Text('Gerar 100 exercícios'),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopicLoadingView extends StatelessWidget {
  const _TopicLoadingView({required this.topic, required this.onCancel});

  final String topic;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xFFEDEDFE), AppColors.background],
            stops: <double>[0, 0.72],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 28),
            child: Column(
              children: <Widget>[
                const _LoadingBrandHeader(),
                const SizedBox(height: 34),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(24, 30, 24, 24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(
                          color: Color(0x140E1835),
                          blurRadius: 26,
                          offset: Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      children: <Widget>[
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0EFFF),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: Text(
                              'NOVO TEMA',
                              style: TextStyle(
                                color: AppColors.primaryDark,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        Text(
                          'Preparando sua prática',
                          textAlign: TextAlign.center,
                          style: Theme.of(
                            context,
                          ).textTheme.headlineMedium?.copyWith(fontSize: 28),
                        ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3F2FF),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              const Icon(
                                Icons.search_rounded,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 9),
                              Flexible(
                                child: Text(
                                  topic,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.primaryDark,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          'A IA está criando um novo lote com\n'
                          '100 exercícios para você.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.ink,
                            fontSize: 17,
                            height: 1.4,
                          ),
                        ),
                        const Spacer(),
                        const SizedBox(
                          width: 122,
                          height: 122,
                          child: CircularProgressIndicator(
                            strokeWidth: 10,
                            color: AppColors.primary,
                            backgroundColor: Color(0xFFE8E8FD),
                          ),
                        ),
                        const SizedBox(height: 28),
                        const Text(
                          'Gerando perguntas e traduções...',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.ink,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Os áudios serão preparados automaticamente '
                          'durante a prática.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.mutedInk,
                            height: 1.35,
                          ),
                        ),
                        const Spacer(),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: onCancel,
                            child: const Text('Cancelar'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LoadingBrandHeader extends StatelessWidget {
  const _LoadingBrandHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(
            Icons.record_voice_over_rounded,
            color: Colors.white,
            size: 27,
          ),
        ),
        const SizedBox(width: 13),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Guolinguo',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'Fluência avançada',
                style: TextStyle(color: AppColors.mutedInk, fontSize: 13),
              ),
            ],
          ),
        ),
        FilledButton.icon(
          onPressed: null,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Temas'),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.current,
    required this.total,
    required this.topic,
    required this.onChooseTopic,
  });

  final int current;
  final int total;
  final String topic;
  final VoidCallback onChooseTopic;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.record_voice_over_rounded,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Guolinguo',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      topic,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.mutedInk,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  OutlinedButton.icon(
                    onPressed: onChooseTopic,
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: const Text('Temas'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 42),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      backgroundColor: Colors.white.withValues(alpha: 0.72),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$current/$total',
                    style: const TextStyle(
                      color: AppColors.primaryDark,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: current / total,
              minHeight: 7,
              backgroundColor: Colors.white.withValues(alpha: 0.8),
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({
    required this.exercise,
    required this.usesAiVoice,
    required this.isPreparingAudio,
    required this.onPlayNormal,
    required this.onPlaySlow,
  });

  final Exercise exercise;
  final bool usesAiVoice;
  final bool isPreparingAudio;
  final VoidCallback onPlayNormal;
  final VoidCallback onPlaySlow;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x140E1835),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          Align(
            alignment: Alignment.centerLeft,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFFE9FAF6),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                child: Text(
                  exercise.context,
                  style: const TextStyle(
                    color: Color(0xFF087D68),
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),
          Text(
            exercise.text,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.headlineMedium?.copyWith(fontSize: 28),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F2FF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              exercise.translation,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: const Color(0xFFF6F6FE),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(
                  Icons.tips_and_updates_outlined,
                  size: 19,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    exercise.focus,
                    style: const TextStyle(
                      color: AppColors.primaryDark,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 30),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                usesAiVoice
                    ? Icons.auto_awesome_rounded
                    : Icons.phone_android_rounded,
                size: 15,
                color: AppColors.mutedInk,
              ),
              const SizedBox(width: 6),
              Text(
                isPreparingAudio
                    ? 'Preparando o áudio...'
                    : usesAiVoice
                        ? 'Voz por IA • fallback do aparelho'
                        : 'Melhor voz disponível no aparelho',
                style: const TextStyle(
                  color: AppColors.mutedInk,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onPlayNormal,
                  icon: const Icon(Icons.volume_up_rounded),
                  label: const Text('Ouvir'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onPlaySlow,
                  icon: const Icon(Icons.slow_motion_video_rounded),
                  label: const Text('Lento'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MicrophonePanel extends StatelessWidget {
  const _MicrophonePanel({
    required this.initializing,
    required this.speechAvailable,
    required this.isListening,
    required this.soundLevel,
    required this.recognizedText,
    required this.errorMessage,
    required this.onStart,
    required this.onStop,
  });

  final bool initializing;
  final bool speechAvailable;
  final bool isListening;
  final double soundLevel;
  final String recognizedText;
  final String? errorMessage;
  final VoidCallback onStart;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final double pulse = isListening
        ? (1 + (soundLevel.abs().clamp(0, 20).toDouble() / 100))
        : 1;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE5E7F3)),
      ),
      child: Column(
        children: <Widget>[
          Text(
            initializing
                ? 'Preparando o microfone...'
                : isListening
                    ? 'Ouvindo — fale a frase completa'
                    : speechAvailable
                        ? 'Toque no microfone e repita'
                        : 'Reconhecimento de voz indisponível',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          AnimatedScale(
            scale: pulse,
            duration: const Duration(milliseconds: 120),
            child: SizedBox(
              width: 82,
              height: 82,
              child: FilledButton(
                onPressed: initializing || !speechAvailable
                    ? null
                    : isListening
                        ? onStop
                        : onStart,
                style: FilledButton.styleFrom(
                  padding: EdgeInsets.zero,
                  shape: const CircleBorder(),
                  backgroundColor:
                      isListening ? AppColors.danger : AppColors.primary,
                ),
                child: Icon(
                  isListening ? Icons.stop_rounded : Icons.mic_rounded,
                  size: 36,
                ),
              ),
            ),
          ),
          if (isListening) ...<Widget>[
            const SizedBox(height: 10),
            const Text(
              'Toque novamente para parar',
              style: TextStyle(color: AppColors.mutedInk, fontSize: 12),
            ),
          ],
          if (recognizedText.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F8FC),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text(
                    'O que foi reconhecido',
                    style: TextStyle(
                      color: AppColors.mutedInk,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    recognizedText,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (errorMessage case final String message) ...<Widget>[
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EvaluationCard extends StatelessWidget {
  const _EvaluationCard({required this.evaluation});

  final SpeechEvaluation evaluation;

  Color get _color => switch (evaluation.level) {
        EvaluationLevel.excellent => AppColors.accent,
        EvaluationLevel.veryGood => const Color(0xFF2E8BCE),
        EvaluationLevel.good => AppColors.primary,
        EvaluationLevel.needsWork => AppColors.warning,
        EvaluationLevel.tryAgain => AppColors.danger,
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _color.withValues(alpha: 0.26)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 62,
            height: 62,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: _color, shape: BoxShape.circle),
            child: Text(
              '${evaluation.score}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 21,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  evaluation.label,
                  style: TextStyle(
                    color: _color,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  evaluation.guidance,
                  style: const TextStyle(color: AppColors.ink, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryView extends StatelessWidget {
  const _SummaryView({
    required this.lesson,
    required this.results,
    required this.reviewItems,
    required this.onRestart,
    required this.onReview,
    required this.onNewTopic,
  });

  final Lesson lesson;
  final Map<int, SpeechEvaluation> results;
  final Set<int> reviewItems;
  final VoidCallback onRestart;
  final VoidCallback onReview;
  final VoidCallback onNewTopic;

  int get _average {
    if (results.isEmpty) return 0;
    final int total = results.values.fold<int>(
      0,
      (int sum, SpeechEvaluation item) => sum + item.score,
    );
    return (total / results.length).round();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xFFEDEDFE), AppColors.background],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: <Widget>[
                const SizedBox(height: 30),
                Container(
                  width: 86,
                  height: 86,
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.celebration_rounded,
                    color: Colors.white,
                    size: 42,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Prática concluída',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Inglês avançado • ${lesson.topic}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.mutedInk),
                ),
                const SizedBox(height: 26),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _MetricCard(
                        value: '$_average',
                        label: 'média',
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _MetricCard(
                        value: '${results.length}/${lesson.exercises.length}',
                        label: 'praticadas',
                        color: AppColors.accent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _MetricCard(
                        value: '${reviewItems.length}',
                        label: 'para revisar',
                        color: AppColors.warning,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                if (reviewItems.isNotEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'Revisão recomendada',
                          style: TextStyle(
                            color: AppColors.ink,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 12),
                        for (final int index in reviewItems)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                const Padding(
                                  padding: EdgeInsets.only(top: 3),
                                  child: Icon(
                                    Icons.refresh_rounded,
                                    size: 17,
                                    color: AppColors.warning,
                                  ),
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Text(
                                    lesson.exercises[index].text,
                                    style: const TextStyle(
                                      color: AppColors.ink,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 24),
                if (reviewItems.isNotEmpty)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: onReview,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Revisar frases difíceis'),
                    ),
                  ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: onRestart,
                    icon: const Icon(Icons.restart_alt_rounded),
                    label: const Text('Recomeçar prática'),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: onNewTopic,
                    icon: const Icon(Icons.tune_rounded),
                    label: const Text('Escolher outro tema'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.value,
    required this.label,
    required this.color,
  });

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: <Widget>[
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 23,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.mutedInk, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
