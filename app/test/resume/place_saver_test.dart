// ST-17 B1: when and what the place saver writes (plan 4 row 1), with a
// fake clock, fake timers and a store in memory.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/go_to/go_to.dart';
import 'package:shravya/src/resume/kept_document.dart';
import 'package:shravya/src/resume/place_saver.dart';
import 'package:shravya/src/voices/voice_engine.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../go_to/go_to_test.dart' show Bench, settle;
import '../preview/sample.dart';

class MemoryPlaceStore implements PlaceStore {
  final writes = <(String, SavedPlace)>[];
  bool fail = false;

  @override
  Future<void> write(String id, SavedPlace place) async {
    await Future<void>.delayed(Duration.zero);
    if (fail) throw StateError('disk full');
    writes.add((id, place));
  }

  SavedPlace get last => writes.last.$2;

  int clears = 0;

  @override
  Future<void> clear(String id) async => clears++;
}

class FakeTimer implements Timer {
  FakeTimer(this.duration, this.callback);
  final Duration duration;
  final void Function() callback;
  bool cancelled = false;
  bool fired = false;

  @override
  void cancel() => cancelled = true;
  @override
  bool get isActive => !cancelled && !fired;
  @override
  int get tick => fired ? 1 : 0;

  void fire() {
    if (!isActive) return;
    fired = true;
    callback();
  }
}

class SaverBench {
  SaverBench() {
    b = Bench([
      placeStoreProvider.overrideWithValue(store),
      placeClockProvider.overrideWithValue(() => now),
      placeTimerProvider.overrideWithValue((d, cb) {
        final t = FakeTimer(d, cb);
        timers.add(t);
        return t;
      }),
      appHidingProvider.overrideWithValue((onHide) {
        hide = onHide;
        return () => hide = null;
      }),
    ]);
    b.c.listen(placeSaverProvider, (_, _) {});
  }

  late final Bench b;
  final store = MemoryPlaceStore();
  final timers = <FakeTimer>[];
  DateTime now = DateTime(2026, 12, 6, 9);
  void Function()? hide;

  PlaceSaver get saver => b.c.read(placeSaverProvider)!;
  List<FakeTimer> get active => timers.where((t) => t.isActive).toList();

  Future<void> later(Duration d) async {
    now = now.add(d);
    await settle();
  }

  Future<void> written() async {
    await settle();
    await saver.idle();
    await settle();
  }

  /// A word in the second sentence of filler(32) (it starts at 33).
  Future<void> secondSentence() async {
    await b.say(SpeechWord(filler(32), 50, 55));
  }

  /// The next chunk: the first sentence of filler(33).
  Future<void> nextChunk() async {
    await b.say(const SpeechDone());
    await b.say(const SpeechStarted());
  }
}

void main() {
  late SaverBench s;
  setUp(() => s = SaverBench());
  tearDown(() => s.b.c.dispose());

  (String, int) at(SavedPlace p) => (p.position.block, p.position.offset);

  test('playing: the first sentence is written at once', () async {
    await s.b.play();
    await s.written();
    expect(s.store.writes, hasLength(1));
    expect(s.store.writes.single.$1, sampleInfo.id);
    expect(at(s.store.last), ('p3-b2', 0));
    expect(s.store.last.finished, isFalse);
    expect(
      s.store.last.scope.toJson(),
      const StartFromScope(PageTarget(3)).toJson(),
    );
  });

  test('a new sentence within 2 s waits, then the newest is written', () async {
    await s.b.play();
    await s.written();
    await s.later(const Duration(milliseconds: 500));
    await s.secondSentence();
    await s.written();
    expect(s.store.writes, hasLength(1)); // Not yet.
    expect(s.active, hasLength(1));
    expect(s.active.single.duration, const Duration(milliseconds: 1500));
    await s.nextChunk(); // A newer sentence while waiting.
    expect(s.active, hasLength(1)); // Still one timer.
    await s.later(const Duration(milliseconds: 1500));
    s.active.single.fire();
    await s.written();
    expect(s.store.writes, hasLength(2));
    expect(at(s.store.last), ('p3-b3', 0)); // The newest.
  });

  test('after 2 s a new sentence is written at once', () async {
    await s.b.play();
    await s.written();
    await s.later(const Duration(seconds: 3));
    await s.secondSentence();
    await s.written();
    expect(s.store.writes, hasLength(2));
    expect(at(s.store.last), ('p3-b2', 33));
  });

  test('words inside the same sentence write nothing', () async {
    await s.b.play();
    await s.written();
    await s.later(const Duration(seconds: 3));
    await s.b.say(SpeechWord(filler(32), 10, 18));
    await s.b.say(SpeechWord(filler(32), 20, 23));
    await s.written();
    expect(s.store.writes, hasLength(1));
    expect(s.active, isEmpty);
  });

  test('Pause writes at once, at the sentence start', () async {
    await s.b.play();
    await s.written();
    await s.later(const Duration(milliseconds: 300));
    await s.secondSentence();
    await s.b.ctl.pause();
    await s.written();
    expect(at(s.store.last), ('p3-b2', 33));
    expect(s.active, isEmpty); // The waiting write is done now.
  });

  test('the app hiding writes at once', () async {
    await s.b.play();
    await s.written();
    await s.later(const Duration(milliseconds: 300));
    await s.secondSentence();
    s.hide!();
    await s.written();
    expect(at(s.store.last), ('p3-b2', 33));
  });

  test('the end writes the place as finished', () async {
    await s.b.play();
    await s.written();
    await s.b.ctl.finishNow();
    await s.written();
    expect(s.store.last.finished, isTrue);
  });

  test('a failure writes where to go on', () async {
    await s.b.play();
    await s.written();
    await s.later(const Duration(milliseconds: 300));
    await s.secondSentence();
    await s.b.say(const SpeechFailed());
    await s.written();
    expect(at(s.store.last), ('p3-b2', 33));
  });

  test('during a Return window: where you were, with its scope', () async {
    await s.b.play(const SectionOnlyScope('s2'));
    await s.written();
    await s.later(const Duration(seconds: 3));
    await s.secondSentence();
    await s.written();
    await s.b.go(const SectionGoTo('s4'));
    await s.b.speaks();
    await s.later(const Duration(seconds: 3));
    await s.b.say(SpeechWord(filler(92), 50, 55));
    await s.b.ctl.pause();
    await s.written();
    expect(at(s.store.last), ('p3-b2', 33));
    expect(s.store.last.scope.toJson(), const SectionOnlyScope('s2').toJson());
  });

  test('the window closing by time writes the new place', () async {
    await s.b.play();
    await s.written();
    await s.b.go(const SectionGoTo('s4'));
    await s.b.speaks();
    await s.later(const Duration(seconds: 3));
    // ST-16's window, 300 ms of real listening in the bench.
    await Future<void>.delayed(const Duration(milliseconds: 450));
    await s.written();
    expect(s.b.c.read(goToProvider).open, isFalse);
    expect(at(s.store.last), ('p9-b2', 0));
  });

  test('Return writes where you were', () async {
    await s.b.play();
    await s.written();
    await s.later(const Duration(seconds: 3));
    await s.secondSentence();
    await s.b.go(const SectionGoTo('s4'));
    await s.b.speaks();
    await s.b.goTo.returnTo();
    await s.written();
    expect(at(s.store.last), ('p3-b2', 33));
  });

  test('a failed write is tried at the next trigger', () async {
    s.store.fail = true;
    await s.b.play();
    await s.written();
    expect(s.store.writes, isEmpty);
    s.store.fail = false;
    await s.b.ctl.pause();
    await s.written();
    expect(at(s.store.last), ('p3-b2', 0));
  });

  test('the same place twice is written once', () async {
    await s.b.play();
    await s.b.ctl.pause();
    await s.written();
    s.hide!();
    await s.written();
    expect(s.store.writes, hasLength(1));
  });

  test('nothing played: nothing written', () async {
    s.hide!();
    await s.written();
    expect(s.store.writes, isEmpty);
  });
}
