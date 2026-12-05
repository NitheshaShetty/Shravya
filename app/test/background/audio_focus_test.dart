// ST-15 B2: audio_session's events, on Android and iOS, as interruptions.
import 'package:audio_session/audio_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/background/audio_focus.dart';

void main() {
  AudioInterruptionEvent e(bool begin, AudioInterruptionType t) =>
      AudioInterruptionEvent(begin, t);

  group('Android', () {
    Interruption map(AudioInterruptionEvent ev) =>
        interruptionFrom(ev, ios: false);

    test('a short loss (call, alarm) and its end', () {
      expect(
        map(e(true, AudioInterruptionType.pause)),
        const InterruptionBegan(lasting: false),
      );
      expect(
        map(e(false, AudioInterruptionType.pause)),
        const InterruptionEnded(resume: true),
      );
    });

    test('a "duck" is short too (spoken audio pauses instead)', () {
      expect(
        map(e(true, AudioInterruptionType.duck)),
        const InterruptionBegan(lasting: false),
      );
      expect(
        map(e(false, AudioInterruptionType.duck)),
        const InterruptionEnded(resume: true),
      );
    });

    test('a lasting loss (another app plays)', () {
      expect(
        map(e(true, AudioInterruptionType.unknown)),
        const InterruptionBegan(lasting: true),
      );
    });
  });

  group('iOS', () {
    Interruption map(AudioInterruptionEvent ev) =>
        interruptionFrom(ev, ios: true);

    test('a begin is short: the end decides', () {
      expect(
        map(e(true, AudioInterruptionType.unknown)),
        const InterruptionBegan(lasting: false),
      );
    });

    test('ended with "should resume", and without', () {
      expect(
        map(e(false, AudioInterruptionType.pause)),
        const InterruptionEnded(resume: true),
      );
      expect(
        map(e(false, AudioInterruptionType.unknown)),
        const InterruptionEnded(resume: false),
      );
    });
  });
}
