import 'package:flutter_test/flutter_test.dart';
import 'package:guolinguo/features/practice/domain/playback_rate.dart';
import 'package:guolinguo/features/practice/services/voice_service.dart';

void main() {
  test('migrates legacy and unknown playback preferences', () {
    expect(PlaybackRate.values, hasLength(3));
    expect(PlaybackRate.fromName('fast'), PlaybackRate.normal);
    expect(PlaybackRate.fromName('verySlow'), PlaybackRate.wordByWord);
    expect(PlaybackRate.fromName('slow'), PlaybackRate.slow);
    expect(PlaybackRate.fromName('wordByWord'), PlaybackRate.wordByWord);
    expect(PlaybackRate.fromName('unknown'), PlaybackRate.normal);
  });

  test('slow playback groups words and stops at punctuation', () {
    expect(VoiceService.splitForSlow('One, two three four five six! Seven'),
        ['One,', 'two three four five', 'six!', 'Seven']);
    expect(VoiceService.splitForSlow('  '), isEmpty);
  });
}
