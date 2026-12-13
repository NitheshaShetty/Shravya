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
import 'package:shravya/src/natural/routing_engine.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/reading/speed.dart';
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
    await b.playOn(max: 8);
    final at = b.state.position!;
    await b.ctl.pause();
    await settle();
    expect(b.state.status, ReadingStatus.paused);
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
}
