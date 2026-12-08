// ST-19 A1, A2: reading fades and stops, or stops at the section's end.
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/go_to/go_to.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/voices/voice_engine.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../go_to/go_to_test.dart' show Bench;

void main() {
  late Bench b;
  late int slept;
  setUp(() {
    b = Bench();
    slept = 0;
    b.ctl.onSlept = () => slept++;
  });
  tearDown(() => b.c.dispose());

  Future<void> sentence() async {
    await b.say(const SpeechDone());
    await b.say(const SpeechStarted());
  }

  /// A word in the second sentence of the first chunk.
  Future<void> secondSentence() async {
    final text = b.engine.queued.first;
    final at = text.indexOf('. ') + 2;
    await b.say(SpeechWord(text, at, at + 3));
  }

  group('A1 the fade', () {
    test('begins at the next sentence, one at a time, quieter', () async {
      await b.play();
      final levels = <double?>[0.8, 0.5, 0.2, null];
      b.ctl.fadeOut(() => levels.removeAt(0));
      expect(b.engine.volumes, [1, 1, 1], reason: 'this sentence goes on');
      await secondSentence();
      expect(b.state.status, ReadingStatus.playing);
      expect(b.engine.volumes, [0.8]);
      final from = b.state.position!;
      expect(from.block, 'p3-b2');
      expect(from.offset, greaterThan(0));
      await b.speaks();
      await sentence();
      await sentence();
      expect(b.engine.volumes, [0.8, 0.5, 0.2]);
      await b.say(const SpeechDone());
      expect(b.state.status, ReadingStatus.paused);
      expect(b.state.position!.block, from.block);
      expect(b.state.position!.offset, from.offset);
      expect(slept, 1);
      // Play after it: the normal volume, from where the fade began.
      await b.ctl.play();
      await b.speaks();
      expect(b.engine.volumes, [1, 1, 1]);
      expect(b.state.position!.offset, from.offset);
    });

    test('a pause during the fade brings the volume back', () async {
      await b.play();
      b.ctl.fadeOut(() => 0.4);
      await secondSentence();
      await b.speaks();
      await b.ctl.pause();
      expect(b.ctl.fading, isFalse);
      await b.ctl.play();
      await b.speaks();
      expect(b.engine.volumes, [1, 1, 1]);
      expect(slept, 0);
    });

    test('a Go to during the fade brings the volume back', () async {
      await b.play();
      b.ctl.fadeOut(() => 0.4);
      await secondSentence();
      await b.speaks();
      await b.go(const PageGoTo(7));
      await b.speaks();
      expect(b.engine.volumes, [1, 1, 1]);
      expect(b.state.position!.block, 'p7-b2');
    });

    test('stopFade: normal volume, reading goes on', () async {
      await b.play();
      b.ctl.fadeOut(() => 0.4);
      await secondSentence();
      await b.speaks();
      await b.ctl.stopFade();
      await b.speaks();
      expect(b.state.status, ReadingStatus.playing);
      expect(b.engine.volumes, [1, 1, 1]);
    });

    test('sleepNow before any sentence ended: paused there', () async {
      await b.play();
      b.ctl.fadeOut(() => 0.4);
      b.ctl.sleepNow();
      expect(b.state.status, ReadingStatus.paused);
      expect(b.state.position!.block, 'p3-b2');
      expect(b.state.position!.offset, 0);
      expect(slept, 1);
    });

    test('not while paused', () async {
      await b.play();
      await b.ctl.pause();
      b.ctl.fadeOut(() => 0.4);
      expect(b.ctl.fading, isFalse);
    });
  });

  group('A2 end of section', () {
    /// Chunks end until reading is no longer playing; the last block.
    Future<String> readOn() async {
      var last = b.state.position!.block;
      for (var i = 0; i < 80; i++) {
        await b.say(const SpeechDone());
        if (b.state.status != ReadingStatus.playing) break;
        await b.speaks();
        if (b.state.status == ReadingStatus.playing) {
          last = b.state.position!.block;
        }
      }
      return last;
    }

    test('pauses at the next section, never speaking it', () async {
      await b.play();
      b.ctl.setStopAtSectionEnd(true);
      expect(await readOn(), startsWith('p5-'));
      expect(b.state.status, ReadingStatus.paused);
      expect(b.state.position!.page, 6);
      expect(b.state.position!.offset, 0);
      expect(slept, 1);
      expect(b.engine.volumes.toSet(), {1.0});
    });

    test('chosen with the next section already queued', () async {
      await b.play(const StartFromScope(PageTarget(5)));
      await b.say(const SpeechDone());
      await b.speaks();
      b.ctl.setStopAtSectionEnd(true);
      expect(await readOn(), startsWith('p5-'));
      expect(b.state.status, ReadingStatus.paused);
      expect(b.state.position!.page, 6);
      expect(slept, 1);
    });

    test('follows a Go to', () async {
      await b.play();
      b.ctl.setStopAtSectionEnd(true);
      await b.go(const SectionGoTo('s3'));
      await b.speaks();
      expect(await readOn(), startsWith('p8-'));
      expect(b.state.status, ReadingStatus.paused);
      expect(b.state.position!.page, 9);
    });

    test('the last section finishes as usual', () async {
      await b.play(const StartFromScope(SectionTarget('s5')));
      b.ctl.setStopAtSectionEnd(true);
      await readOn();
      expect(b.state.status, ReadingStatus.finished);
      expect(slept, 0);
    });

    test('turned off with a chunk kept back: reads on', () async {
      await b.play(const StartFromScope(PageTarget(5)));
      await b.ctl.pause();
      b.ctl.setStopAtSectionEnd(true);
      await b.ctl.play();
      await b.speaks();
      for (var i = 0; i < 2; i++) {
        await b.say(const SpeechDone());
        await b.speaks();
      }
      b.ctl.setStopAtSectionEnd(false);
      await b.say(const SpeechDone());
      await b.speaks();
      expect(b.state.status, ReadingStatus.playing);
      expect(b.state.position!.page, 6);
    });
  });
}
