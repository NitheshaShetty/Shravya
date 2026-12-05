// Moving while paused, finishing now, the player's jumps and buttons, and
// the kept switch (ST-14 tasks B1 to B3).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/player/jumps.dart';
import 'package:shravya/src/player/player_actions.dart';
import 'package:shravya/src/player/player_view.dart';
import 'package:shravya/src/player/text_walker.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_document.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/reading/speed.dart';
import 'package:shravya/src/voices/sample.dart';
import 'package:shravya/src/voices/voice_engine.dart';
import 'package:shravya/src/voices/voice_info.dart';
import 'package:shravya/src/voices/voice_state.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../import/fakes.dart';
import '../preview/sample.dart';
import '../voices/fake_engine.dart';

final voices = nameVoices([voice('en-in-x-ena-local', 'en-IN')]);

Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// Past the 20 ms pause in the tests, and the jump's reads.
Future<void> afterPause() async {
  await Future<void>.delayed(const Duration(milliseconds: 40));
  await settle();
}

class Player {
  Player(this.c, this.engine, this.doc);
  final ProviderContainer c;
  final FakeEngine engine;
  final PreviewDocument doc;

  ReadingController get reading => c.read(readingProvider.notifier);
  ReadingState get state => c.read(readingProvider);
  PlayerActions get actions => c.read(playerActionsProvider.notifier);
  TextWalker get walker => TextWalker(PreviewChunkSource(doc), doc.pageCount);
  String get at => '${state.position!.block}:${state.position!.offset}';

  Position pos(String block, [int offset = 0]) => Position(
    documentId: doc.map.documentId,
    fingerprint: doc.map.fingerprint,
    block: block,
    offset: offset,
    page: pageOfBlockId(block)!,
    section: null,
    updatedAt: '2026-12-05T00:00:00Z',
  );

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

  /// Where a skip from [block]:[offset] should land, by the walker.
  Future<String> expected(
    String block,
    int offset, {
    required int chars,
    required bool back,
    ScopeEdges edges = const ScopeEdges(),
  }) async {
    final t = await skipTarget(
      walker,
      block: block,
      offset: offset,
      chars: chars,
      back: back,
      edges: edges,
    );
    return t == null ? 'end' : '${t.block}:${t.offset}';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Player setUpWith({double speed = 1.0}) {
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
          (ref) => DocumentVoice(voice: voices[0], language: 'en'),
        ),
        speedStoreProvider.overrideWithValue(MemorySpeedStore(speed)),
        speedPauseProvider.overrideWithValue(const Duration(milliseconds: 20)),
      ],
    );
    addTearDown(c.dispose);
    c.listen(readingProvider, (_, _) {});
    c.listen(sampleProvider, (_, _) {});
    c.listen(playerActionsProvider, (_, _) {});
    return Player(c, engine, doc);
  }

  group('B1 move while paused, finish now', () {
    test('moveTo from idle: paused there, and Play goes on from it', () async {
      final p = setUpWith();
      await p.reading.moveTo(p.pos('p4-b3', 40));
      expect(p.state.status, ReadingStatus.paused);
      expect(p.at, 'p4-b3:40');
      expect(p.reading.resolved, isNotNull);
      expect(p.engine.queued, isEmpty);
      await p.reading.play();
      await settle();
      expect(p.engine.queued.first, startsWith('It talks about'));
    });

    test('moveTo while playing stops the speech and stays paused', () async {
      final p = setUpWith();
      await p.reading.play();
      await settle();
      await p.say(const SpeechStarted());
      final stops = p.engine.stops;
      await p.reading.moveTo(p.pos('p6-b2'));
      await settle();
      expect(p.state.status, ReadingStatus.paused);
      expect(p.engine.stops, stops + 1);
      // Late events from the old run change nothing.
      await p.say(const SpeechDone());
      expect(p.at, 'p6-b2:0');
    });

    test('moveTo after the end, and the kept scope stays', () async {
      final p = setUpWith();
      await p.choose(const PageRangeScope(3, 3));
      await p.reading.play();
      await settle();
      await p.reading.finishNow();
      expect(p.state.status, ReadingStatus.finished);
      expect(p.state.scope, const PageRangeScope(3, 3));
      await p.reading.moveTo(p.pos('p3-b3'));
      expect(p.state.status, ReadingStatus.paused);
      expect(p.state.scope, const PageRangeScope(3, 3));
    });

    test('finishNow while playing stops the engine', () async {
      final p = setUpWith();
      await p.reading.play();
      await settle();
      await p.say(const SpeechStarted());
      final stops = p.engine.stops;
      await p.reading.finishNow();
      expect(p.state.status, ReadingStatus.finished);
      expect(p.engine.stops, stops + 1);
    });
  });

  group('B2 the jumps', () {
    test('Forward 15 while paused moves the place only', () async {
      final p = setUpWith();
      await p.reading.moveTo(p.pos('p3-b2'));
      final want = await p.expected('p3-b2', 0, chars: 225, back: false);
      p.actions.tap(Jump.forward);
      expect(p.c.read(playerActionsProvider), Jump.forward);
      await afterPause();
      expect(p.at, want);
      expect(p.state.status, ReadingStatus.paused);
      expect(p.engine.queued, isEmpty);
      expect(p.c.read(playerActionsProvider), isNull);
    });

    test('three quick taps go back 45 seconds, with one restart', () async {
      final p = setUpWith();
      await p.reading.startFrom(p.pos('p5-b4'));
      await settle();
      await p.say(const SpeechStarted());
      final want = await p.expected('p5-b4', 0, chars: 675, back: true);
      final prepared = p.engine.prepared.length;
      for (var i = 0; i < 3; i++) {
        p.actions.tap(Jump.back);
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      await afterPause();
      expect(p.engine.prepared.length, prepared + 1);
      expect(p.state.status, ReadingStatus.starting);
      expect(p.at, want);
      expect(want, isNot('p5-b4:0'));
    });

    test('the distance follows the speed', () async {
      final p = setUpWith(speed: 2);
      await p.reading.moveTo(p.pos('p3-b2'));
      final want = await p.expected('p3-b2', 0, chars: 450, back: false);
      p.actions.tap(Jump.forward);
      await afterPause();
      expect(p.at, want);
    });

    test('Forward past the end of a range finishes', () async {
      final p = setUpWith();
      await p.choose(const PageRangeScope(3, 3));
      await p.reading.play();
      await settle();
      await p.say(const SpeechStarted());
      await p.reading.moveTo(p.pos('p3-b4', 40));
      p.actions.tap(Jump.forward);
      await afterPause();
      expect(p.state.status, ReadingStatus.finished);
    });

    test('Next and Previous section, playing and paused', () async {
      final p = setUpWith();
      await p.reading.moveTo(p.pos('p4-b2'));
      p.actions.tap(Jump.nextSection);
      await afterPause();
      expect(p.at, 'p6-b2:0');
      // Just started s3: Previous goes to s2.
      p.actions.tap(Jump.previousSection);
      await afterPause();
      expect(p.at, 'p3-b2:0');
      // Two quick taps of Next: s3, then s4.
      p.actions.tap(Jump.nextSection);
      p.actions.tap(Jump.nextSection);
      await afterPause();
      expect(p.at, 'p9-b2:0');
      // Well into s4, playing: Previous starts s4 again.
      await p.reading.startFrom(p.pos('p10-b3'));
      await settle();
      await p.say(const SpeechStarted());
      p.actions.tap(Jump.previousSection);
      await afterPause();
      expect(p.at, 'p9-b2:0');
      expect(p.state.status, ReadingStatus.starting);
    });

    test('the section buttons', () async {
      final p = setUpWith();
      Future<PlayerButtons> buttons() async {
        await settle();
        return p.c.read(playerButtonsProvider.future);
      }

      await p.reading.moveTo(p.pos('p1-b2'));
      var b = await buttons();
      expect((b.previousSection, b.nextSection), (false, true));
      await p.reading.moveTo(p.pos('p12-b3'));
      b = await buttons();
      expect((b.previousSection, b.nextSection), (true, false));
      await p.reading.moveTo(p.pos('p4-b2'));
      b = await buttons();
      expect((b.previousSection, b.nextSection), (true, true));
    });

    test('no place yet: nothing happens', () async {
      final p = setUpWith();
      p.actions.tap(Jump.forward);
      await afterPause();
      expect(p.state.status, ReadingStatus.idle);
      final b = await p.c.read(playerButtonsProvider.future);
      expect((b.previousSection, b.nextSection), (false, false));
    });
  });

  group('B3 the kept switch', () {
    test('Wave first; a bad value reads as Wave', () {
      expect(MemoryPlayerViewStore().initial, PlayerView.wave);
      expect(playerViewFrom(null), PlayerView.wave);
      expect(playerViewFrom('nonsense'), PlayerView.wave);
      expect(playerViewFrom('text'), PlayerView.text);
    });

    test('a choice is saved, and read back after a restart', () {
      final store = MemoryPlayerViewStore();
      final c = ProviderContainer(
        overrides: [playerViewStoreProvider.overrideWithValue(store)],
      );
      addTearDown(c.dispose);
      expect(c.read(playerViewProvider), PlayerView.wave);
      c.read(playerViewProvider.notifier).set(PlayerView.text);
      expect(store.saved, PlayerView.text);
      final again = ProviderContainer(
        overrides: [
          playerViewStoreProvider.overrideWithValue(
            MemoryPlayerViewStore(store.saved!),
          ),
        ],
      );
      addTearDown(again.dispose);
      expect(again.read(playerViewProvider), PlayerView.text);
    });
  });
}
