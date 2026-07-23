import 'package:guolinguo/features/practice/domain/exercise.dart';

class Lesson {
  const Lesson({
    required this.id,
    required this.topic,
    required this.title,
    required this.level,
    required this.exercises,
    this.generatedByAi = false,
  });

  final String id;
  final String topic;
  final String title;
  final String level;
  final List<Exercise> exercises;
  final bool generatedByAi;

  factory Lesson.fromJson(Map<String, dynamic> json) {
    final Object? rawExercises = json['exercises'];
    if (rawExercises is! List<Object?> || rawExercises.isEmpty) {
      throw const FormatException('A prática não contém exercícios.');
    }

    final List<Exercise> exercises = rawExercises.map((Object? item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Formato de exercício inválido.');
      }
      return Exercise.fromJson(item);
    }).toList(growable: false);

    return Lesson(
      id: _requiredString(json, 'id'),
      topic: _requiredString(json, 'topic'),
      title: _requiredString(json, 'title'),
      level: _requiredString(json, 'level'),
      exercises: exercises,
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
