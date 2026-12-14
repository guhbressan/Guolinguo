import 'package:guolinguo/features/practice/domain/exercise.dart';
import 'package:guolinguo/features/practice/domain/practice_preferences.dart';

class Lesson {
  const Lesson({
    required this.id,
    required this.topic,
    required this.title,
    required this.level,
    required this.exercises,
    this.dialogueMode = DialogueMode.continuous,
    this.generatedByAi = false,
  });

  final String id;
  final String topic;
  final String title;
  final String level;
  final List<Exercise> exercises;
  final DialogueMode dialogueMode;
  final bool generatedByAi;

  int get repetitionCount => exercises.fold<int>(
        0,
        (int count, Exercise exercise) => count + (exercise.hasAnswer ? 2 : 1),
      );

  factory Lesson.fromJson(Map<String, dynamic> json) {
    final Object? rawExercises = json['exercises'];
    if (rawExercises is! List<Object?> || rawExercises.isEmpty) {
      throw const FormatException('A prática não contém diálogos.');
    }

    final List<Exercise> exercises = rawExercises.map((Object? item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Formato de diálogo inválido.');
      }
      return Exercise.fromJson(item);
    }).toList(growable: false);

    return Lesson(
      id: _requiredString(json, 'id'),
      topic: _requiredString(json, 'topic'),
      title: _requiredString(json, 'title'),
      level: _requiredString(json, 'level'),
      exercises: exercises,
      dialogueMode: DialogueMode.fromApiValue(json['dialogueMode'] as String?),
      generatedByAi: json['generatedByAi'] == true,
    );
  }

  static String _requiredString(Map<String, dynamic> json, String key) {
    final Object? value = json[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Campo inválido na prática: $key');
    }
    return value.trim();
  }
}
