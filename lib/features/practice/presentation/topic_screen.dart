import 'package:flutter/material.dart';
import 'package:guolinguo/core/theme/app_theme.dart';
import 'package:guolinguo/features/practice/data/hostel_lesson.dart';
import 'package:guolinguo/features/practice/domain/lesson.dart';
import 'package:guolinguo/features/practice/presentation/practice_screen.dart';
import 'package:guolinguo/features/practice/services/lesson_service.dart';

class TopicScreen extends StatefulWidget {
  const TopicScreen({super.key});

  @override
  State<TopicScreen> createState() => _TopicScreenState();
}

class _TopicScreenState extends State<TopicScreen> {
  static const List<String> _suggestions = <String>[
    'Tecnologia e IA',
    'Viagens',
    'Vida social',
    'Trabalho',
    'Negociação',
    'Academia',
  ];

  final TextEditingController _topicController = TextEditingController();
  final LessonService _lessonService = LessonService();
  bool _isGenerating = false;
  String? _errorMessage;

  @override
  void dispose() {
    _topicController.dispose();
    super.dispose();
  }

  Future<void> _generateLesson() async {
    if (_isGenerating) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _isGenerating = true;
      _errorMessage = null;
    });

    try {
      final Lesson lesson = await _lessonService.generate(
        topic: _topicController.text,
        exerciseCount: 100,
      );
      if (!mounted) return;
      await _openLesson(lesson);
    } on LessonGenerationException catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = error.message);
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  Future<void> _openDemo() => _openLesson(hostelDemoLesson);

  Future<void> _openLesson(Lesson lesson) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => PracticeScreen(lesson: lesson),
      ),
    );
  }

  void _selectSuggestion(String topic) {
    _topicController.text = topic;
    _topicController.selection = TextSelection.collapsed(
      offset: _topicController.text.length,
    );
    setState(() => _errorMessage = null);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xFFEAEAFE), AppColors.background],
            stops: <double>[0, 0.62],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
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
                    const Column(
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
                          'Fluência por repetição guiada',
                          style: TextStyle(
                            color: AppColors.mutedInk,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 42),
                Text(
                  'Sobre o que você\nquer praticar hoje?',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontSize: 34,
                        height: 1.08,
                      ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'A IA prepara frases naturais em inglês sobre o tema que '
                  'você escolher. Você ouve, repete e recebe uma avaliação.',
                  style: TextStyle(
                    color: AppColors.mutedInk,
                    fontSize: 16,
                    height: 1.48,
                  ),
                ),
                const SizedBox(height: 28),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x120E1835),
                        blurRadius: 24,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'Tema da prática',
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _topicController,
                        enabled: !_isGenerating,
                        textInputAction: TextInputAction.done,
                        maxLength: 80,
                        onSubmitted: (_) => _generateLesson(),
                        onChanged: (_) {
                          if (_errorMessage != null) {
                            setState(() => _errorMessage = null);
                          }
                        },
                        decoration: const InputDecoration(
                          hintText: 'Ex.: inteligência artificial no trabalho',
                          counterText: '',
                          prefixIcon: Icon(Icons.auto_awesome_rounded),
                          filled: true,
                          fillColor: Color(0xFFF7F7FC),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(
                              Radius.circular(17),
                            ),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _suggestions
                            .map(
                              (String topic) => ActionChip(
                                label: Text(topic),
                                onPressed: _isGenerating
                                    ? null
                                    : () => _selectSuggestion(topic),
                                side: BorderSide.none,
                                backgroundColor: const Color(0xFFF0F0FD),
                                labelStyle: const TextStyle(
                                  color: AppColors.primaryDark,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            )
                            .toList(growable: false),
                      ),
                      if (_errorMessage case final String message) ...<Widget>[
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF4E6),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            message,
                            style: const TextStyle(
                              color: Color(0xFF975A16),
                              fontWeight: FontWeight.w600,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _isGenerating ? null : _generateLesson,
                          icon: _isGenerating
                              ? const SizedBox.square(
                                  dimension: 19,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.4,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.auto_awesome_rounded),
                          label: Text(
                            _isGenerating
                                ? 'Criando sua prática...'
                                : 'Gerar 100 exercícios',
                          ),
                        ),
                      ),
                      if (!_lessonService.isConfigured) ...<Widget>[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _isGenerating ? null : _openDemo,
                            icon: const Icon(Icons.play_circle_outline_rounded),
                            label: const Text('Abrir demonstração de hostel'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const _SessionDetails(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SessionDetails extends StatelessWidget {
  const _SessionDetails();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE3E4F4)),
      ),
      child: const Column(
        children: <Widget>[
          _DetailRow(
            icon: Icons.translate_rounded,
            text: 'Tradução em português já visível',
          ),
          SizedBox(height: 12),
          _DetailRow(
            icon: Icons.volume_up_rounded,
            text: 'Áudio inicia automaticamente',
          ),
          SizedBox(height: 12),
          _DetailRow(
            icon: Icons.speed_rounded,
            text: 'Inglês avançado • 100 exercícios',
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, color: AppColors.primary, size: 20),
        const SizedBox(width: 11),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: AppColors.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
