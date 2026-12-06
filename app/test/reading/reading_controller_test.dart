// The reading controller (ST-13 tasks C1 and C2, spec 4.3 to 4.6).
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/background/media_controls.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_document.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/reading/speech_chunk.dart';
import 'package:shravya/src/reading/speed.dart';
import 'package:shravya/src/voices/sample.dart';
import 'package:shravya/src/voices/voice_engine.dart';
import 'package:shravya/src/voices/voice_info.dart';
import 'package:shravya/src/voices/voice_state.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../background/fakes.dart';
import '../import/fakes.dart';
import '../preview/sample.dart';
import '../voices/fake_engine.dart';

final voices = nameVoices([
  voice('en-in-x-ena-local', 'en-IN'),
  voice('en-in-x-enc-network', 'en-IN', needsInternet: true),
]);

/// Lets the feed's reads and the stream events go through.
Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class Reading {
  Reading(this.c, this.engine, this.doc);
  final ProviderContainer c;
  final FakeEngine engine;
  final PreviewDocument doc;

  ReadingController get ctl => c.read(readingProvider.notifier);
  ReadingState get state => c.read(readingProvider);
  Position? get at => state.position;

  /// What the engine holds and hasn't finished.
  int done = 0;
  List<String> get waiting => engine.queued.sublist(done);

  Future<void> say(SpeechEvent e) async {
    engine.say(e);
    await settle();
  }

  /// The engine speaks the next queued chunk to its end.
  Future<void> speakOne() async {
    await say(const SpeechStarted());
    await say(const SpeechDone());
    done++;
  }

  Future<void> choose(Scope scope) async {
    final resolved = await resolveScope(
      doc.map,
      PreviewChunkSource(doc),
      scope,
    );
    await c.read(previewControllerProvider.notifier).choose(scope, resolved);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Reading setUpWith({
    VoiceInfo? voice,
    double speed = 1.0,
    List<Override> extra = const [],
  }) {
    final doc = sampleDoc();
    final engine = FakeEngine(voices.map((v) => v.raw).toList());
    final c = ProviderContainer(
      overrides: [
        voiceEngineProvider.overrideWithValue(engine),
        importControllerProvider.overrideWith(
          () => FixedController(sampleReady(), []),
        ),
        previewDocumentProvider.overrideWith((ref) => doc),
        documentVoiceProvider.overrideWith(
          (ref) => DocumentVoice(voice: voice ?? voices[0], language: 'en'),
        ),
        speedStoreProvider.overrideWithValue(MemorySpeedStore(speed)),
        speedPauseProvider.overrideWithValue(const Duration(milliseconds: 20)),
        ...extra,
      ],
    );
    addTearDown(c.dispose);
    c.listen(readingProvider, (_, _) {});
    c.listen(sampleProvider, (_, _) {});
    return Reading(c, engine, doc);
  }

  group('C1 play, position, end', () {
    test('play: the voice and speed, then 3 chunks queued', () async {
      final r = setUpWith(speed: 1.25);
      await r.ctl.play();
      await settle();
      expect(r.engine.prepared.single.$1.id, 'en-in-x-ena-local');
      expect(r.engine.prepared.single.$2, 0.625);
      expect(r.engine.queued, [
        'Overview',
        'This spec covers the plan for the third quarter.',
        'Faster import of long files',
      ]);
      expect(r.state.status, ReadingStatus.starting);
      await r.say(const SpeechStarted());
      expect(r.state.status, ReadingStatus.playing);
      expect(
        (r.at!.block, r.at!.offset, r.at!.page, r.at!.section),
        ('p1-b2', 0, 1, 's1'),
      );
    });

    test('words move the position; never more than 3 waiting', () async {
      final r = setUpWith();
      await r.choose(const StartFromScope(PageTarget(3)));
      await r.ctl.play();
      await settle();
      final first = r.engine.queued.first;
      expect(first, filler(32));
      await r.say(const SpeechStarted());
      await r.say(SpeechWord(first, 40, 45));
      expect((r.at!.block, r.at!.offset, r.at!.page), ('p3-b2', 40, 3));
      expect(r.at!.section, 's2');
      expect(r.at!.documentId, r.doc.map.documentId);
      for (var i = 0; i < 10; i++) {
        expect(r.waiting.length, lessThanOrEqualTo(queuedChunks));
        await r.speakOne();
      }
      expect(r.waiting.length, queuedChunks);
    });

    Future<String> finishOf(Reading r) async {
      await r.ctl.play();
      await settle();
      var last = '';
      for (
        var i = 0;
        i < 200 && r.state.status != ReadingStatus.finished;
        i++
      ) {
        await r.say(const SpeechStarted());
        last = r.at!.block;
        await r.say(const SpeechDone());
        r.done++;
      }
      expect(r.state.status, ReadingStatus.finished);
      return last;
    }

    test('one section only finishes after its last block', () async {
      final r = setUpWith();
      await r.choose(const SectionOnlyScope('s3'));
      expect(await finishOf(r), 'p8-b4');
      expect(r.state.scope, const SectionOnlyScope('s3'));
    });

    test('a page range finishes after its last page', () async {
      final r = setUpWith();
      await r.choose(const PageRangeScope(4, 5));
      expect(await finishOf(r), 'p5-b4');
    });

    test('the whole document, a section and a tapped block', () async {
      final whole = setUpWith();
      expect(await finishOf(whole), 'p12-b4');
      final section = setUpWith();
      await section.choose(const StartFromScope(SectionTarget('s5')));
      expect(await finishOf(section), 'p12-b4');
      final tapped = setUpWith();
      await tapped.choose(const StartFromScope(BlockTarget('p12-b3')));
      await tapped.ctl.play();
      await settle();
      expect(tapped.engine.queued, [filler(123), filler(124)]);
    });

    test('a page with no text is told when reading gets there', () async {
      final r = setUpWith();
      await r.ctl.play();
      await settle();
      for (var i = 0; i < 5; i++) {
        await r.speakOne();
        expect(r.state.skipped, isNull);
      }
      await r.say(const SpeechStarted());
      expect(r.at!.page, 3);
      expect(r.state.skipped, const SkippedPages(2, 2));
      await r.say(const SpeechDone());
      await r.say(const SpeechStarted());
      expect(r.state.skipped, isNull);
    });

    test('late events after a stop are ignored', () async {
      final r = setUpWith();
      await r.ctl.play();
      await settle();
      await r.say(const SpeechStarted());
      await r.ctl.stop();
      expect(r.state.status, ReadingStatus.idle);
      await r.say(const SpeechCancelled());
      await r.say(const SpeechDone());
      await r.say(const SpeechStarted());
      expect(r.state.status, ReadingStatus.idle);
      expect(r.engine.stops, 1);
      // A new run: an old Done before its first Started changes nothing.
      await r.ctl.play();
      await settle();
      await r.say(const SpeechDone());
      expect(r.engine.queued.length, 3);
      await r.say(const SpeechStarted());
      expect(r.at!.block, 'p1-b2');
    });
  });

  group('C2 pause, resume, start from, speed, errors', () {
    Future<Reading> onFiller({
      double speed = 1.0,
      VoiceInfo? voice,
      List<Override> extra = const [],
    }) async {
      final r = setUpWith(speed: speed, voice: voice, extra: extra);
      await r.choose(const StartFromScope(PageTarget(3)));
      await r.ctl.play();
      await settle();
      await r.say(const SpeechStarted());
      // In the second sentence of filler(32), which starts at 33.
      await r.say(SpeechWord(filler(32), 50, 55));
      return r;
    }

    test('pause keeps the sentence start; resume reads it again', () async {
      final r = await onFiller();
      await r.ctl.pause();
      expect(r.state.status, ReadingStatus.paused);
      expect((r.at!.block, r.at!.offset), ('p3-b2', 33));
      expect(r.engine.stops, 1);
      await r.ctl.play();
      await settle();
      expect(r.engine.prepared, hasLength(2));
      expect(r.engine.queued.first, filler(32).substring(33));
    });

    test('start from a position mid-sentence starts at the sentence', () async {
      final r = setUpWith();
      await r.ctl.startFrom(
        Position(
          documentId: r.doc.map.documentId,
          fingerprint: r.doc.map.fingerprint,
          block: 'p7-b3',
          offset: 60,
          page: 7,
          section: 's3',
          updatedAt: '',
        ),
      );
      await settle();
      expect(r.engine.queued.first, filler(73).substring(33));
    });

    test('a speed change restarts at the sentence; a burst once', () async {
      final r = await onFiller();
      final speed = r.c.read(speedProvider.notifier);
      speed.set(1.5);
      speed.set(1.75);
      speed.set(2.0);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await settle();
      expect(r.engine.prepared.map((p) => p.$2), [0.5, 1.0]);
      expect(r.engine.queued.first, filler(32).substring(33));
    });

    test('a speed change while paused waits for Play', () async {
      final r = await onFiller();
      await r.ctl.pause();
      r.c.read(speedProvider.notifier).set(0.5);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(r.engine.prepared, hasLength(1));
      await r.ctl.play();
      await settle();
      expect(r.engine.prepared.last.$2, 0.25);
    });

    test('a failure stops at the sentence; Play tries again', () async {
      final r = await onFiller();
      await r.say(const SpeechFailed());
      expect(r.state.status, ReadingStatus.failed);
      expect(r.state.network, isFalse);
      expect(r.at!.offset, 33);
      await r.ctl.play();
      await settle();
      expect(r.engine.queued.first, filler(32).substring(33));
    });

    test(
      'network failures: from the engine, or a voice that needs it',
      () async {
        final r = await onFiller();
        await r.say(const SpeechFailed(network: true));
        expect(r.state.network, isTrue);
        final n = await onFiller(voice: voices[1]);
        await n.say(const SpeechFailed());
        expect(n.state.network, isTrue);
      },
    );

    // ST-16 A2.
    test('useScope changes the scope without speaking', () async {
      final r = await onFiller();
      await r.ctl.pause();
      await settle();
      final queued = r.engine.queued.length;
      final resolved = await resolveScope(
        r.doc.map,
        PreviewChunkSource(r.doc),
        const PageRangeScope(4, 4),
      );
      r.ctl.useScope(const PageRangeScope(4, 4), resolved);
      await settle();
      expect(r.state.scope, const PageRangeScope(4, 4));
      expect(r.state.status, ReadingStatus.paused);
      expect(r.engine.queued.length, queued); // nothing spoken
      expect(r.ctl.resolved!.endBlock, resolved.endBlock);
    });

    test('sentencePosition: the sentence start while playing', () async {
      final r = await onFiller();
      // In the second sentence of filler(32), which starts at 33.
      final at = r.ctl.sentencePosition!;
      expect(at.block, r.at!.block);
      expect(at.offset, 33);
      await r.ctl.pause();
      await settle();
      expect(r.ctl.sentencePosition, r.state.position);
    });

    void hideAndShow(void Function() whileHidden) {
      final binding = TestWidgetsFlutterBinding.instance;
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      whileHidden();
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    }

    // ST-15 C3: reading goes on in the background.
    test('hiding the app keeps reading', () async {
      final r = await onFiller(
        extra: [mediaControlsProvider.overrideWithValue(FakeMediaControls())],
      );
      late ReadingStatus hidden;
      hideAndShow(() => hidden = r.state.status);
      await settle();
      expect(hidden, ReadingStatus.playing);
      expect(r.state.status, ReadingStatus.playing);
    });

    test('without the media service, hiding pauses (as before)', () async {
      final r = await onFiller();
      hideAndShow(() {});
      await settle();
      expect(r.state.status, ReadingStatus.paused);
    });

    test(
      'one speaker: a sample pauses reading, reading stops a sample',
      () async {
        final r = await onFiller();
        const texts = SampleTexts(english: 'Hello.', hindi: 'नमस्ते।');
        await r.c.read(sampleProvider.notifier).play(voices[0], texts);
        await settle();
        expect(r.state.status, ReadingStatus.paused);
        expect(r.c.read(sampleProvider).playing, isTrue);
        await r.ctl.play();
        await settle();
        expect(r.c.read(sampleProvider).playing, isFalse);
        expect(r.state.active, isTrue);
      },
    );
  });
}
