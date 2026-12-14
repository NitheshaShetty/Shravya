// ST-15 C1 and C2: the media bridge with a fake phone side. What the lock
// screen shows, what its buttons do, and interruptions end to end.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/l10n/app_localizations_en.dart';
import 'package:shravya/src/background/audio_focus.dart';
import 'package:shravya/src/background/media_bridge.dart';
import 'package:shravya/src/background/media_controls.dart';
import 'package:shravya/src/background/silence.dart';
import 'package:shravya/src/library/library.dart';
import 'package:shravya/src/library/library_store.dart';
import 'package:shravya/src/player/text_walker.dart' show compareAt;
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_document.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/reading/speed.dart';
import 'package:shravya/src/voices/voice_engine.dart';
import 'package:shravya/src/voices/voice_info.dart';
import 'package:shravya/src/voices/voice_state.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../import/fakes.dart';
import '../preview/sample.dart';
import '../voices/fake_engine.dart' hide voice;
import '../voices/fake_engine.dart' as fe show voice;
import 'fakes.dart';

final voice = nameVoices([fe.voice('en-in-x-ena-local', 'en-IN')]).first;

Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class Bench {
  Bench({
    bool sections = true,
    bool granted = true,
    List<Override> extra = const [],
  }) {
    doc = sampleDoc(sections: sections);
    engine = FakeEngine([voice.raw]);
    focus = FakeAudioFocus(granted: granted);
    c = ProviderContainer(
      overrides: [
        voiceEngineProvider.overrideWithValue(engine),
        ...fixedImport(sampleReady(), []),
        previewDocumentProvider.overrideWith((ref) => doc),
        documentVoiceProvider.overrideWith(
          (ref) => DocumentVoice(voice: voice, language: 'en'),
        ),
        speedStoreProvider.overrideWithValue(MemorySpeedStore()),
        speedPauseProvider.overrideWithValue(const Duration(milliseconds: 20)),
        mediaControlsProvider.overrideWithValue(controls),
        audioFocusProvider.overrideWithValue(focus),
        silenceProvider.overrideWithValue(silence),
        mediaStringsProvider.overrideWithValue(AppLocalizationsEn()),
        ...extra,
      ],
    );
    c.listen(mediaBridgeProvider, (_, _) {});
  }

  late final PreviewDocument doc;
  late final FakeEngine engine;
  late final FakeAudioFocus focus;
  final controls = FakeMediaControls();
  final silence = FakeSilence();
  late final ProviderContainer c;

  ReadingController get ctl => c.read(readingProvider.notifier);
  ReadingState get state => c.read(readingProvider);
  MediaBridge get bridge => c.read(mediaBridgeProvider);

  Future<void> say(SpeechEvent e) async {
    engine.say(e);
    await settle();
  }

  /// Reading page 3 (section "2. Market"), speaking.
  Future<void> playPage3() async {
    final resolved = await resolveScope(
      doc.map,
      PreviewChunkSource(doc),
      const StartFromScope(PageTarget(3)),
    );
    await c
        .read(previewControllerProvider.notifier)
        .choose(const StartFromScope(PageTarget(3)), resolved);
    await ctl.play();
    await settle();
    await say(const SpeechStarted());
  }
}

void main() {
  late Bench b;
  setUp(() => b = Bench());
  tearDown(() => b.c.dispose());

  group('C1 what the phone shows', () {
    test('nothing before reading', () async {
      await settle();
      expect(b.controls.shown, isEmpty);
    });

    test('playing: the title and "section · Page X of N"', () async {
      await b.playPage3();
      expect(
        b.controls.last,
        MediaInfo(
          title: b.doc.map.title,
          line: '2. Market · Page 3 of 12',
          playing: true,
        ),
      );
    });

    test('a rename shows at once (ST-18)', () async {
      b.c.dispose();
      final item = LibraryItem(
        ready: sampleReady(),
        info: ItemInfo(
          added: DateTime(2026, 12, 1),
          pages: 12,
          pageKind: PageKind.pdf,
          mapTitle: 'Q3 Product Spec',
        ),
      );
      b = Bench(
        extra: [
          startLibraryProvider.overrideWithValue([item]),
        ],
      );
      await b.playPage3();
      expect(b.controls.last!.title, 'Q3 Product Spec');
      b.c.read(libraryProvider.notifier).state = [
        item.copyWith(info: item.info.copyWith(title: 'My spec')),
      ];
      await settle();
      expect(b.controls.last!.title, 'My spec');
      expect(b.controls.last!.line, '2. Market · Page 3 of 12');
    });

    test('no sections: "Page X of N"', () async {
      b.c.dispose();
      b = Bench(sections: false);
      await b.playPage3();
      expect(b.controls.last!.line, 'Page 3 of 12');
    });

    test('words on the same page send nothing new', () async {
      await b.playPage3();
      final n = b.controls.shown.length;
      final head = b.engine.queued.first;
      await b.say(SpeechWord(head, 0, 4));
      await b.say(SpeechWord(head, 5, 9));
      expect(b.controls.shown.length, n);
    });

    test('a new page sends the new line', () async {
      await b.playPage3();
      // Speak chunks until reading reaches page 4.
      for (var i = 0; i < 40 && b.state.position!.page == 3; i++) {
        await b.say(const SpeechDone());
        await b.say(const SpeechStarted());
      }
      expect(b.state.position!.page, 4);
      expect(b.controls.last!.line, '2. Market · Page 4 of 12');
    });

    test('paused: shown with Play; failed: shown paused too', () async {
      await b.playPage3();
      await b.ctl.pause();
      await settle();
      expect(b.controls.last!.playing, isFalse);
      expect(b.controls.cleared, 0);
      await b.ctl.play();
      await settle();
      await b.say(const SpeechStarted());
      await b.say(const SpeechFailed());
      expect(b.state.status, ReadingStatus.failed);
      expect(b.controls.last!.playing, isFalse);
      expect(b.controls.cleared, 0);
    });

    test('stop clears, and gives the sound back', () async {
      await b.playPage3();
      expect(b.focus.taken, 1);
      await b.ctl.stop();
      await settle();
      expect(b.controls.cleared, 1);
      expect(b.focus.released, 1);
    });

    test('the end clears, and gives the sound back', () async {
      await b.playPage3();
      await b.ctl.finishNow();
      await settle();
      expect(b.state.status, ReadingStatus.finished);
      expect(b.controls.cleared, 1);
      expect(b.focus.released, 1);
    });
  });

  group('C1 the buttons', () {
    test('pause and play', () async {
      await b.playPage3();
      b.controls.press(MediaCommand.pause);
      await settle();
      expect(b.state.status, ReadingStatus.paused);
      b.controls.press(MediaCommand.play);
      await settle();
      expect(b.state.active, isTrue);
    });

    test('forward and back are the player\'s 15 seconds', () async {
      await b.playPage3();
      await b.ctl.pause();
      await settle();
      final start = b.state.position!;
      b.controls.press(MediaCommand.forward);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await settle();
      final ahead = b.state.position!;
      expect(
        compareAt(ahead.block, ahead.offset, start.block, start.offset),
        greaterThan(0),
      );
      expect(b.state.status, ReadingStatus.paused); // paused: moves only
      b.controls.press(MediaCommand.back);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await settle();
      final back = b.state.position!;
      expect(
        compareAt(back.block, back.offset, ahead.block, ahead.offset),
        lessThan(0),
      );
    });

    test('stop (also: swiped away) ends reading and clears', () async {
      await b.playPage3();
      b.controls.press(MediaCommand.stop);
      await settle();
      expect(b.state.status, ReadingStatus.idle);
      expect(b.controls.cleared, 1);
    });
  });

  group('3.4a the silent sound', () {
    test('runs while playing, stops on pause and goes on with play', () async {
      expect(b.silence.on, isFalse);
      await b.playPage3();
      expect(b.silence.on, isTrue);
      await b.ctl.pause();
      await settle();
      expect(b.silence.on, isFalse);
      await b.ctl.play();
      await settle();
      expect(b.silence.on, isTrue);
    });

    test('stops on stop, the end and a failure', () async {
      await b.playPage3();
      await b.ctl.stop();
      await settle();
      expect(b.silence.on, isFalse);
      await b.playPage3();
      await b.ctl.finishNow();
      await settle();
      expect(b.silence.on, isFalse);
      await b.ctl.play();
      await settle();
      await b.say(const SpeechStarted());
      await b.say(const SpeechFailed());
      expect(b.silence.on, isFalse);
    });

    test('stops when a call pauses reading', () async {
      await b.playPage3();
      b.focus.send(const InterruptionBegan(lasting: false));
      await settle();
      expect(b.silence.on, isFalse);
    });
  });

  group('ST-29 waiting through a short interruption', () {
    // Android 12 doesn't let an app in the background start its service
    // again: while reading will go on by itself, the controls keep it.
    test('a notification sound: waiting, then playing', () async {
      await b.playPage3();
      b.focus.send(const InterruptionBegan(lasting: false));
      await settle();
      expect(b.state.status, ReadingStatus.paused);
      expect(b.controls.last!.waiting, isTrue);
      b.focus.send(const InterruptionEnded(resume: true));
      await settle();
      expect(b.controls.last!.waiting, isFalse);
      expect(b.controls.last!.playing, isTrue);
    });

    test('Pause while waiting: paused, no longer waiting', () async {
      await b.playPage3();
      b.focus.send(const InterruptionBegan(lasting: false));
      await settle();
      b.controls.press(MediaCommand.pause);
      await settle();
      expect(b.controls.last!.waiting, isFalse);
      expect(b.controls.last!.playing, isFalse);
    });

    test('an end without going on: no longer waiting', () async {
      await b.playPage3();
      b.focus.send(const InterruptionBegan(lasting: false));
      await settle();
      b.focus.send(const InterruptionEnded(resume: false));
      await settle();
      expect(b.state.status, ReadingStatus.paused);
      expect(b.controls.last!.waiting, isFalse);
    });

    test('another app plays: paused, not waiting', () async {
      await b.playPage3();
      b.focus.send(const InterruptionBegan(lasting: true));
      await settle();
      expect(b.controls.last!.waiting, isFalse);
      expect(b.controls.last!.playing, isFalse);
    });
  });

  group('C2 interruptions', () {
    test('a call: pause, then go on when it ends', () async {
      await b.playPage3();
      b.focus.send(const InterruptionBegan(lasting: false));
      await settle();
      expect(b.state.status, ReadingStatus.paused);
      expect(b.controls.last!.playing, isFalse);
      b.focus.send(const InterruptionEnded(resume: true));
      await settle();
      expect(b.state.active, isTrue);
    });

    test('paused by the user during the call: stays paused', () async {
      await b.playPage3();
      b.focus.send(const InterruptionBegan(lasting: false));
      await settle();
      b.controls.press(MediaCommand.pause);
      await settle();
      b.focus.send(const InterruptionEnded(resume: true));
      await settle();
      expect(b.state.status, ReadingStatus.paused);
    });

    test('another app plays: pause, and no going on', () async {
      await b.playPage3();
      b.focus.send(const InterruptionBegan(lasting: true));
      await settle();
      expect(b.state.status, ReadingStatus.paused);
      b.focus.send(const InterruptionEnded(resume: true));
      await settle();
      expect(b.state.status, ReadingStatus.paused);
    });

    test('headphones out: pause, and no going on', () async {
      await b.playPage3();
      b.focus.send(const BecameNoisy());
      await settle();
      expect(b.state.status, ReadingStatus.paused);
      expect(b.bridge.rules.resumeAfter, isFalse);
    });

    test('Play during a call: the phone says no, so it waits paused', () async {
      b.c.dispose();
      b = Bench(granted: false);
      await b.playPage3();
      expect(b.state.status, ReadingStatus.paused);
    });

    test('every start asks for the sound again', () async {
      await b.playPage3();
      b.focus.send(const InterruptionBegan(lasting: true));
      await settle();
      b.controls.press(MediaCommand.play);
      await settle();
      expect(b.focus.taken, 2);
    });
  });
}
