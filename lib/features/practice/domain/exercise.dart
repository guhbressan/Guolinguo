class Exercise {
  const Exercise({
    required this.id,
    required this.text,
    required this.translation,
    required this.context,
    required this.focus,
    required this.expectedDuration,
    this.phonetic = '',
  });

  final String id;
  final String text;
  final String translation;
  final String phonetic;
  final String context;
  final String focus;
  final Duration expectedDuration;

  factory Exercise.fromJson(Map<String, dynamic> json) {
    return Exercise(
      id: _requiredString(json, 'id'),
      text: _requiredString(json, 'text'),
      translation: _requiredString(json, 'translation'),
      phonetic: _optionalString(json, 'phonetic'),
      context: _requiredString(json, 'context'),
      focus: _requiredString(json, 'focus'),
      expectedDuration: Duration(
        milliseconds: _requiredPositiveInt(json, 'expectedDurationMs'),
      ),
    );
  }

  static String _requiredString(Map<String, dynamic> json, String key) {
    final Object? value = json[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Campo inválido no exercício: $key');
    }
    return value.trim();
  }

  static String _optionalString(Map<String, dynamic> json, String key) {
    final Object? value = json[key];
    return value is String ? value.trim() : '';
  }

  static int _requiredPositiveInt(Map<String, dynamic> json, String key) {
    final Object? value = json[key];
    if (value is! num || value <= 0) {
      throw FormatException('Campo inválido no exercício: $key');
    }
    return value.round();
  }
}
