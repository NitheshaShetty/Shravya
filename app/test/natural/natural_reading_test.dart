// ST-29 A4: reading with a natural voice, through the router, with the
// real reading controller and media bridge. The maker and the player are
// fakes; everything between them is the app's own.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/l10n/app_localizations_en.dart';
import 'package:shravya/src/background/audio_focus.dart';
import 'package:shravya/src/background/media_bridge.dart';
import 'package:shravya/src/background/media_controls.dart';
import 'package:shravya/src/background/silence.dart';
import 'package:shravya/src/natural/catalog.dart';
import 'package:shravya/src/natural/natural_engine.dart';
import 'package:shravya/src/natural/pack_state.dart';
import 'package:shravya/src/natural/routing_engine.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/reading/speed.dart';
import 'package:shravya/src/voices/voice_engine.dart';
import 'package:shravya/src/voices/voice_info.dart';
import 'package:shravya/src/voices/voice_state.dart';

import '../background/fakes.dart';
import '../import/fakes.dart';
import '../preview/sample.dart';
import '../voices/fake_engine.dart';
import 'fakes.dart';

Future<void> settle() async {
  for (var i = 0; i < 30; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class Bench {
  Bench({bool natural = true}) {
    dir = Directory.systemTemp.createTempSync('speech');
    final phoneVoice = voice('en-in-x-ena-local', 'en-IN');
    phone = FakeEngine([phoneVoice]);
    engine = NaturalEngine(
      maker: maker,
      player: clips,
      speechDir: dir,
      platform: TargetPlatform.android,
    );
    final chosen = nameVoices([
      natural ? naturalRawVoice(naturalVoices[0]) : phoneVoice,
    ]).first;
    c = ProviderContainer(
      overrides: [
        voiceEngineProvider.overrideWithValue(RoutingEngine(phone, engine)),
        naturalEngineProvider.overrideWithValue(engine),
        ...fixedImport(sampleReady(), []),
        previewDocumentProvider.overrideWith((ref) => doc),
        documentVoiceProvider.overrideWith(
          (ref) => DocumentVoice(voice: chosen, language: 'hi'),
        ),
        speedStoreProvider.overrideWithValue(MemorySpeedStore()),
        speedPauseProvider.overrideWithValue(const Duration(milliseconds: 20)),
        mediaControlsProvider.overrideWithValue(FakeMediaControls()),
        audioFocusProvider.overrideWithValue(FakeAudioFocus(granted: true)),
        silenceProvider.overrideWithValue(silence),
        mediaStringsProvider.overrideWithValue(AppLocalizationsEn()),
      ],
    );
    c.listen(readingProvider, (_, _) {});
    c.listen(mediaBridgeProvider, (_, _) {});
  }

  final doc = sampleDoc();
  late final Directory dir;
  late final FakeEngine phone;
  final maker = FakeMaker();
  final clips = FakeClips();
  late final NaturalEngine engine;
  final silence = FakeSilence();
  late final ProviderContainer c;

  ReadingController get ctl => c.read(readingProvider.notifier);
  ReadingState get state => c.read(readingProvider);

  /// Plays every clip made so far, and those made meanwhile, up to [max].
  Future<int> playOn({int max = 1000}) async {
    var n = 0;
    while (n < max && clips.playNext()) {
      n++;
      await settle();
    }
    return n;
  }

  void dispose() {
    c.dispose();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  }
}

void main() {
  late Bench b;
  tearDown(() => b.dispose());

  test('a natural voice loads when its document opens', () async {
    b = Bench();
    await b.c.read(documentVoiceProvider.future);
    b.c.read(warmNaturalProvider);
    await settle();
    expect(b.maker.loads, [naturalVoices[0].id]);
  });

  test('before Play, the first pieces are made; Play uses them', () async {
    b = Bench();
    await b.c.read(documentVoiceProvider.future);
    b.c.read(warmNaturalProvider);
    await settle();
    final before = [for (final m in b.maker.made) m.$2];
    expect(before, isNotEmpty);
    await b.ctl.play();
    await settle();
    final after = [for (final m in b.maker.made) m.$2];
    expect(after.take(before.length), before);
    expect(after.where((t) => t == before.first), hasLength(1));
    await b.playOn(max: 3);
    expect(b.state.status, ReadingStatus.playing);
  });

  test('after a pause, the first pieces are made again before Play', () async {
    b = Bench();
    b.c.listen(warmNaturalProvider, (_, _) {});
    await b.ctl.play();
    await settle();
    await b.playOn(max: 4);
    await b.ctl.pause();
    await settle();
    await settle();
    final paused = b.maker.made.length;
    final first = b.maker.made.last.$2;
    expect(b.clips.queued, isEmpty);
    await b.ctl.play();
    await settle();
    // Made while paused, and not made again on Play.
    expect(b.maker.made.skip(paused - 1).where((m) => m.$2 == first),
        hasLength(1));
    expect(b.clips.queued, isNotEmpty);
  });

  test('a phone voice loads nothing early', () async {
    b = Bench(natural: false);
    await b.c.read(documentVoiceProvider.future);
    b.c.read(warmNaturalProvider);
    await settle();
    expect(b.maker.loads, isEmpty);
  });

  test('reads the whole document to its end', () async {
    b = Bench();
    await b.ctl.play();
    await settle();
    expect(b.phone.prepared, isEmpty);
    expect(b.maker.made, isNotEmpty);
    expect(b.maker.made.first.$1, naturalVoices[0].id);
    await b.playOn();
    expect(b.state.status, ReadingStatus.finished);
    expect(b.state.position!.page, 12);
  });

  test('the place follows the pieces played', () async {
    b = Bench();
    await b.ctl.play();
    await settle();
    await b.playOn(max: 12);
    expect(b.state.status, ReadingStatus.playing);
    final page = b.state.position!.page;
    expect(page, greaterThan(1));
    await b.playOn(max: 12);
    expect(b.state.position!.page, greaterThanOrEqualTo(page));
  });

  test('pause stops the sound; play goes on from the sentence', () async {
    b = Bench();
    await b.ctl.play();
    await settle();
    await b.playOn(max: 6);
    final was = b.state.position!;
    await b.ctl.pause();
    await settle();
    expect(b.state.status, ReadingStatus.paused);
    // The sentence being read, or the next one if a block just ended.
    final at = b.state.position!;
    expect(at.page, greaterThanOrEqualTo(was.page));
    expect(b.clips.queued, isEmpty);
    final made = b.maker.made.length;
    await b.ctl.play();
    await settle();
    expect(b.maker.made.length, greaterThan(made));
    // The first piece made again is where reading paused.
    expect(b.state.position!.block, at.block);
  });

  test('a new speed makes speech at that speed', () async {
    b = Bench();
    await b.ctl.play();
    await settle();
    await b.playOn(max: 3);
    b.c.read(speedProvider.notifier).set(1.5);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    await settle();
    expect(b.maker.made.last.$3, 1.5);
  });

  test('no silent sound with a natural voice; it plays real sound', () async {
    b = Bench();
    await b.ctl.play();
    await settle();
    await b.playOn(max: 2);
    expect(b.silence.starts, 0);
  });

  test('the silent sound still runs with a phone voice', () async {
    b = Bench(natural: false);
    await b.ctl.play();
    await settle();
    expect(b.silence.starts, 1);
    expect(b.maker.made, isEmpty);
  });

  test(
    'the natural voice stops: the phone voice goes on, and says so',
    () async {
      b = Bench();
      await b.ctl.play();
      await settle();
      await b.playOn(max: 4);
      final at = b.state.position!;
      b.maker.fail = true;
      await b.playOn(max: 20);
      await settle();
      expect(b.phone.prepared, isNotEmpty);
      expect(b.phone.prepared.last.$1.natural, isNull);
      expect(b.state.notice, ReadingNotice.naturalStopped);
      expect(b.state.position!.page, greaterThanOrEqualTo(at.page));
      expect(b.c.read(stoppedNaturalProvider), {naturalVoices[0].id});
      // The phone voice reads: its events move reading on.
      b.phone.say(const SpeechStarted());
      await settle();
      expect(b.state.status, ReadingStatus.playing);
      expect(b.c.read(readingProvider.notifier).readsNatural, isFalse);
    },
  );

  test(
    'a voice too slow for the speed: said once, with a speed that works',
    () async {
      b = Bench();
      b.maker.pace = 0.8;
      b.c.read(speedProvider.notifier).set(2.0);
      await b.ctl.play();
      await settle();
      await b.playOn(max: 6);
      expect(b.state.notice, ReadingNotice.slow);
      expect(b.state.slowAt, 2.0);
      // 2 x 0.8 x 0.9 = 1.44: the step below is 1.25.
      expect(b.state.worksAt, 1.25);
    },
  );

  test('a voice fast enough says nothing', () async {
    b = Bench();
    b.maker.pace = 1.6;
    await b.ctl.play();
    await settle();
    await b.playOn(max: 6);
    expect(b.state.notice, isNull);
  });
}
