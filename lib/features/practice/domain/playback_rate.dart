/// Speech playback modes shared by settings and practice.
enum PlaybackRate {
  normal(1.0),
  slow(0.75),
  wordByWord(0.75);

  const PlaybackRate(this.multiplier);
  final double multiplier;

  String get labelKey => switch (this) {
        PlaybackRate.normal => 'normalSpeed',
        PlaybackRate.slow => 'slow',
        PlaybackRate.wordByWord => 'slowReplay',
      };

  static PlaybackRate fromName(String? value) => switch (value) {
        'slow' => PlaybackRate.slow,
        'verySlow' || 'wordByWord' => PlaybackRate.wordByWord,
        _ => PlaybackRate.normal,
      };
}
