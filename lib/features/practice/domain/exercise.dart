class Exercise {
  const Exercise({
    required this.id,
    required this.text,
    required this.translation,
    required this.phonetic,
    required this.context,
    required this.focus,
    required this.expectedDuration,
  });

  final String id;
  final String text;
  final String translation;
  final String phonetic;
  final String context;
  final String focus;
  final Duration expectedDuration;
}
