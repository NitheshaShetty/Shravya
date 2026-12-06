// ST-16 A3, B1, B2: jumps, the Return window and the resume position, with
// the fake engine and a short window.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/go_to/go_to.dart';
import 'package:shravya/src/resume/kept_document.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/player/player_actions.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_document.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/reading/speech_chunk.dart';
import 'package:shravya/src/reading/speed.dart';
import 'package:shravya/src/voices/voice_engine.dart';
import 'package:shravya/src/voices/voice_info.dart';
import 'package:shravya/src/voices/voice_state.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../import/fakes.dart';
import '../preview/sample.dart';
import '../voices/fake_engine.dart' hide voice;
import '../voices/fake_engine.dart' as fe show voice;

final voice = nameVoices([fe.voice('en-in-x-ena-local', 'en-IN')]).first;

const span = Duration(milliseconds: 300);

Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<void> wait(Duration d) async {
  await Future<void>.delayed(d);
  await settle();
}

class Bench {
  /// [extra]: more overrides (ST-17's place saver tests). [open]: the open
  /// document at start (ST-17's restart tests); the sample by default.
  Bench([List<Override> extra = const [], KeptDocument? open]) {
    doc = sampleDoc();
    engine = FakeEngine([voice.raw]);
    c = ProviderContainer(
      overrides: [
        voiceEngineProvider.overrideWithValue(engine),
        importControllerProvider.overrideWith(
          () => FixedController(sampleReady(), []),
        ),
        keptDocumentProvider.overrideWithValue(
          open ?? KeptDocument(sampleReady()),
        ),
        previewDocumentProvider.overrideWith((ref) => doc),
        documentVoiceProvider.overrideWith(
          (ref) => DocumentVoice(voice: voice, language: 'en'),
        ),
        speedStoreProvider.overrideWithValue(MemorySpeedStore()),
        speedPauseProvider.overrideWithValue(const Duration(milliseconds: 20)),
        returnWindowProvider.overrideWithValue(span),
        ...extra,
      ],
    );
    c.listen(readingProvider, (_, _) {});
    c.listen(goToProvider, (_, _) {});
    c.listen(resumePositionProvider, (_, _) {});
  }

  late final PreviewDocument doc;
  late final FakeEngine engine;
  late final ProviderContainer c;

  ReadingController get ctl => c.read(readingProvider.notifier);
  ReadingState get state => c.read(readingProvider);
  GoToController get goTo => c.read(goToProvider.notifier);
  GoToState get window => c.read(goToProvider);
  Position? get resume => c.read(resumePositionProvider);

  Future<void> say(SpeechEvent e) async {
    engine.say(e);
    await settle();
  }

  Future<void> choose(Scope scope) async {
    final resolved = await resolveScope(
      doc.map,
      PreviewChunkSource(doc),
      scope,
    );
    await c.read(previewControllerProvider.notifier).choose(scope, resolved);
  }

  /// Reads from the kept scope's start (page 3 unless chosen), speaking.
  Future<void> play([Scope scope = const StartFromScope(PageTarget(3))]) async {
    await choose(scope);
    await ctl.play();
    await settle();
    await say(const SpeechStarted());
  }

  /// The engine starts speaking after a jump that restarted reading.
  Future<void> speaks() => say(const SpeechStarted());

  Future<void> go(GoToTarget t) async {
    await goTo.go(t);
    await settle();
  }
}

void main() {
  late Bench b;
  setUp(() => b = Bench());
  tearDown(() => b.c.dispose());

  group('A3 jumps', () {
    test('a section while playing: reading starts there', () async {
      await b.play();
      await b.go(const SectionGoTo('s3'));
      await b.speaks();
      expect(b.state.status, ReadingStatus.playing);
      expect(b.state.position!.block, 'p6-b2');
    });

    test('a page while playing: its first text', () async {
      await b.play();
      await b.go(const PageGoTo(7));
      await b.speaks();
      expect(b.state.position!.block, 'p7-b2');
    });

    test('a page with no text: the next one, with the note', () async {
      await b.play(const StartFromScope(PageTarget(5)));
      await b.go(const PageGoTo(2));
      await b.speaks();
      expect(b.state.position!.block, 'p3-b2');
      expect(b.state.skipped, isNotNull);
      expect(b.state.skipped!.first, 2);
    });

    test('paused: the place moves, still paused', () async {
      await b.play();
      await b.ctl.pause();
      await settle();
      await b.go(const SectionGoTo('s4'));
      expect(b.state.status, ReadingStatus.paused);
      expect(b.state.position!.block, 'p9-b2');
    });

    test('paused at a page: its first spoken text, not its header', () async {
      await b.play();
      await b.ctl.pause();
      await settle();
      await b.go(const PageGoTo(9));
      expect(b.state.position!.block, 'p9-b2');
      expect(b.state.position!.section, 's4');
      expect(b.state.skipped, isNull);
    });

    test(
      'paused at a page with no text: the next page, with the note',
      () async {
        await b.play(const StartFromScope(PageTarget(5)));
        await b.ctl.pause();
        await settle();
        await b.go(const PageGoTo(2));
        expect(b.state.status, ReadingStatus.paused);
        expect(b.state.position!.block, 'p3-b2');
        expect(b.state.skipped, const SkippedPages(2, 2));
      },
    );

    test('not started: paused at the target, no window', () async {
      await b.go(const PageGoTo(8));
      expect(b.state.status, ReadingStatus.paused);
      expect(b.state.position!.page, 8);
      expect(b.window.open, isFalse);
    });

    test('finished: paused at the target', () async {
      await b.play();
      await b.ctl.finishNow();
      await settle();
      await b.go(const PageGoTo(4));
      expect(b.state.status, ReadingStatus.paused);
      expect(b.state.position!.page, 4);
    });

    test('the sentence being read: nothing happens', () async {
      await b.play(const StartFromScope(SectionTarget('s3')));
      final before = b.state.position;
      await b.go(const SectionGoTo('s3'));
      expect(b.state.position, before);
      expect(b.window.open, isFalse);
    });

    test('inside the scope: the scope stays', () async {
      await b.play(const SectionOnlyScope('s3'));
      await b.go(const PageGoTo(7));
      expect(b.state.scope, const SectionOnlyScope('s3'));
    });

    test('outside a section only: read from the target to the end', () async {
      await b.play(const SectionOnlyScope('s3'));
      await b.go(const SectionGoTo('s5'));
      expect(
        b.state.scope!.toJson(),
        const StartFromScope(SectionTarget('s5')).toJson(),
      );
      expect(b.ctl.resolved!.endBlock, isNull); // to the end
    });

    test('outside a page range: read from the page to the end', () async {
      await b.play(const PageRangeScope(4, 5));
      await b.go(const PageGoTo(9));
      expect(
        b.state.scope!.toJson(),
        const StartFromScope(PageTarget(9)).toJson(),
      );
    });

    test('the whole document holds every target', () async {
      await b.play(const WholeScope());
      await b.go(const PageGoTo(11));
      expect(b.state.scope, const WholeScope());
    });
  });

  group('B1 the Return window', () {
    test('opens at a jump, on where you were (the sentence)', () async {
      await b.play();
      final here = b.ctl.sentencePosition;
      await b.go(const SectionGoTo('s4'));
      expect(b.window.open, isTrue);
      expect(b.window.from!.block, here!.block);
      expect(b.window.from!.offset, here.offset);
    });

    test('closes after its time of listening', () async {
      await b.play();
      await b.go(const SectionGoTo('s4'));
      await b.speaks();
      await wait(span ~/ 2);
      expect(b.window.open, isTrue);
      await wait(span);
      expect(b.window.open, isFalse);
    });

    test('paused time does not count', () async {
      await b.play();
      await b.go(const SectionGoTo('s4'));
      await b.speaks();
      await wait(span ~/ 2);
      await b.ctl.pause();
      await settle();
      await wait(span * 2);
      expect(b.window.open, isTrue);
      await b.ctl.play();
      await settle();
      await b.speaks();
      await wait(span);
      expect(b.window.open, isFalse);
    });

    test('a second jump keeps the first place and starts again', () async {
      await b.play();
      final first = b.ctl.sentencePosition!;
      await b.go(const SectionGoTo('s4'));
      await b.speaks();
      await wait(span * 2 ~/ 3);
      await b.go(const SectionGoTo('s5'));
      await b.speaks();
      await wait(span * 2 ~/ 3);
      expect(b.window.open, isTrue);
      expect(b.window.from!.block, first.block);
    });

    test('a move (Forward 15) keeps it', () async {
      await b.play();
      await b.go(const SectionGoTo('s4'));
      await b.speaks();
      b.c.read(playerActionsProvider.notifier).tap(Jump.forward);
      await wait(const Duration(milliseconds: 60));
      await b.speaks();
      expect(b.window.open, isTrue);
    });

    test('the end closes it', () async {
      await b.play();
      await b.go(const SectionGoTo('s4'));
      await b.ctl.finishNow();
      await settle();
      expect(b.window.open, isFalse);
    });

    test('a new document closes it', () async {
      await b.play();
      await b.go(const SectionGoTo('s4'));
      b.c.read(openDocumentProvider.notifier).close();
      await settle();
      expect(b.c.read(goToProvider).open, isFalse);
    });

    test('Return while playing: back there, the scope too', () async {
      await b.play(const SectionOnlyScope('s3'));
      final first = b.ctl.sentencePosition!;
      await b.go(const SectionGoTo('s5'));
      await b.speaks();
      await b.goTo.returnTo();
      await settle();
      await b.speaks();
      expect(b.window.open, isFalse);
      expect(b.state.scope, const SectionOnlyScope('s3'));
      expect(b.state.position!.block, first.block);
      expect(b.state.status, ReadingStatus.playing);
    });

    test('Return while paused: back there, still paused', () async {
      await b.play();
      final first = b.ctl.sentencePosition!;
      await b.go(const SectionGoTo('s4'));
      await b.ctl.pause();
      await settle();
      await b.goTo.returnTo();
      await settle();
      expect(b.state.status, ReadingStatus.paused);
      expect(b.state.position!.block, first.block);
      expect(b.state.position!.offset, first.offset);
    });
  });

  group('B2 the resume position', () {
    test('follows reading with no window', () async {
      await b.play();
      expect(b.resume, b.state.position);
    });

    test('stays at where you were during the window', () async {
      await b.play();
      final first = b.ctl.sentencePosition!;
      await b.go(const SectionGoTo('s4'));
      await b.speaks();
      expect(b.resume!.block, first.block);
      expect(b.state.position!.block, 'p9-b2');
    });

    test('moves to the reading position after the time', () async {
      await b.play();
      await b.go(const SectionGoTo('s4'));
      await b.speaks();
      await wait(span * 2);
      expect(b.resume, b.state.position);
      expect(b.resume!.block, 'p9-b2');
    });

    test('after Return: where you were', () async {
      await b.play();
      final first = b.ctl.sentencePosition!;
      await b.go(const SectionGoTo('s4'));
      await b.goTo.returnTo();
      await settle();
      expect(b.resume!.block, first.block);
    });

    test('Stop during the window keeps where you were', () async {
      await b.play();
      final first = b.ctl.sentencePosition!;
      await b.go(const SectionGoTo('s4'));
      await b.ctl.stop();
      await settle();
      expect(b.window.open, isFalse); // no banner
      expect(b.resume!.block, first.block);
      // Until reading starts again.
      await b.ctl.play();
      await settle();
      expect(b.c.read(goToProvider).kept, isNull);
    });
  });
}
