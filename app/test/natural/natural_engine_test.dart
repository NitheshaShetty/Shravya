import 'dart:async';
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/natural/catalog.dart';
import 'package:shravya/src/natural/natural_engine.dart';
import 'package:shravya/src/natural/pieces.dart';
import 'package:shravya/src/natural/routing_engine.dart';
import 'package:shravya/src/reading/speed.dart';
import 'package:shravya/src/voices/voice_engine.dart';

import '../voices/fake_engine.dart';
import 'fakes.dart';

void main() {
  late Directory dir;
  late FakeMaker maker;
  late FakeClips clips;
  late NaturalEngine engine;
  late List<SpeechEvent> events;
  late List<SampleEvent> samples;
  final meena = naturalRawVoice(naturalVoiceById('natural:rasa-1:18')!);
  final ananya = naturalRawVoice(naturalVoiceById('natural:kokoro-hi-1:0')!);

  setUp(() {
    dir = Directory.systemTemp.createTempSync('speech');
    maker = FakeMaker();
    clips = FakeClips();
    engine = NaturalEngine(
      maker: maker,
      player: clips,
      speechDir: dir,
      platform: TargetPlatform.android,
    );
    events = [];
    samples = [];
    engine.speech.listen(events.add);
    engine.events.listen(samples.add);
  });

  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  /// A fresh engine made inside the fake clock, so its events arrive.
  void fresh() {
    clips = FakeClips();
    engine = NaturalEngine(
      maker: maker,
      player: clips,
      speechDir: dir,
      platform: TargetPlatform.android,
    );
    events = [];
    engine.speech.listen(events.add);
  }

  Future<void> settle() async {
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test('lists every natural voice', () async {
    final list = await engine.voices();
    expect(list, hasLength(naturalVoices.length));
    expect(list.every((v) => v.natural != null), isTrue);
    expect(list.first.engineName, 'Ananya');
  });

  test('makes pieces in order, a few ahead, at the chosen speed', () async {
    await engine.prepare(meena, engineRate(1.5, TargetPlatform.android));
    await engine.enqueue('One. Two. Three. Four. Five. Six. Seven.');
    await settle();
    expect(
      maker.made.map((m) => m.$2),
      ['One. ', 'Two. ', 'Three. ', 'Four. ', 'Five. '].take(aheadPieces),
    );
    expect(maker.made.every((m) => m.$3 == 1.5), isTrue);
    expect(clips.queued, hasLength(aheadPieces));
    clips
      ..start(0)
      ..end(0);
    await settle();
    expect(maker.made, hasLength(aheadPieces + 1));
  });

  group('made before Play', () {
    const text = 'One. Two. Three. Four. Five. Six. Seven.';
    List<String> made() => [for (final m in maker.made) m.$2];

    test('Play uses the pieces made before it', () async {
      await engine.premake(meena.natural!, 0.5, text);
      expect(made(), ['One. ', 'Two. ', 'Three. ']);
      expect(clips.queued, isEmpty);
      await engine.prepare(meena, 0.5);
      await engine.enqueue(text);
      await settle();
      expect(made(), ['One. ', 'Two. ', 'Three. ', 'Four. ', 'Five. ']);
      expect(clips.queued, hasLength(aheadPieces));
      clips.start(0);
      await settle();
      expect(events.first, isA<SpeechStarted>());
    });

    test('other text drops them and deletes their files', () async {
      await engine.premake(meena.natural!, 0.5, text);
      final files = dir.listSync().length;
      expect(files, 3);
      await engine.prepare(meena, 0.5);
      await engine.enqueue('Other.');
      await settle();
      expect(made().last, 'Other.');
      expect(dir.listSync(), hasLength(1));
    });

    test('another speed or voice drops them', () async {
      await engine.premake(meena.natural!, 0.5, text);
      await engine.prepare(meena, engineRate(1.5, TargetPlatform.android));
      await engine.enqueue(text);
      await settle();
      expect(made().where((t) => t == 'One. '), hasLength(2));
      await engine.stop();
      await engine.premake(meena.natural!, 0.5, text);
      await engine.prepare(ananya, 0.5);
      await engine.enqueue(text);
      await settle();
      expect(maker.made.last.$1, ananya.id);
    });

    test('Play while a piece is being made waits for it', () async {
      maker.hold = Completer<void>();
      unawaited(engine.premake(meena.natural!, 0.5, text));
      await settle();
      await engine.prepare(meena, 0.5);
      final playing = engine.enqueue(text);
      await settle();
      maker.hold!.complete();
      maker.hold = null;
      await playing;
      await settle();
      expect(made(), ['One. ', 'Two. ', 'Three. ', 'Four. ', 'Five. ']);
    });

    test('the same text again is not made twice', () async {
      await engine.premake(meena.natural!, 0.5, text);
      await engine.premake(meena.natural!, 0.5, text);
      expect(made(), hasLength(3));
    });
  });

  test('the first piece of a reading is short', () async {
    await engine.prepare(meena, 0.5);
    final long = List.filled(30, 'word').join(' ');
    await engine.enqueue(long);
    await settle();
    expect(maker.made.first.$2.length, lessThanOrEqualTo(firstPieceLength));
    await engine.enqueue('Next text.');
    await settle();
  });

  test('started, words and done for each text, in order', () async {
    await engine.prepare(meena, 0.5);
    await engine.enqueue('One two. Three four.');
    await engine.enqueue('Five.');
    await settle();
    clips.start(0);
    await settle();
    expect(events.whereType<SpeechStarted>(), hasLength(1));
    expect((events.last as SpeechWord).start, 0);
    clips
      ..end(0)
      ..start(1);
    await settle();
    final w = events.last as SpeechWord;
    expect(w.text, 'One two. Three four.');
    expect(w.start, 9);
    expect(events.whereType<SpeechDone>(), isEmpty);
    clips.end(1);
    await settle();
    expect(events.whereType<SpeechDone>(), hasLength(1));
    clips.start(2);
    await settle();
    expect(events.whereType<SpeechStarted>(), hasLength(2));
    expect((events.last as SpeechWord).text, 'Five.');
  });

  test('words follow the time played', () {
    fakeAsync((async) {
      fresh();
      engine.prepare(meena, 0.5);
      async.flushMicrotasks();
      engine.enqueue('aaaa bbbb cccc dddd');
      async.flushMicrotasks();
      clips.start(0);
      // 19 letters: 1.9 s; at 1 s, about halfway.
      clips.position = const Duration(milliseconds: 1000);
      async.elapse(wordEvery);
      final w = events.last as SpeechWord;
      expect(w.start, 10);
      expect(w.end, 14);
    });
  });

  test('each text plays at its own volume (the sleep fade)', () async {
    await engine.prepare(meena, 0.5);
    await engine.enqueue('Loud.');
    await engine.enqueue('Soft.', volume: 0.4);
    await settle();
    clips
      ..start(0)
      ..end(0)
      ..start(1);
    expect(clips.volumes, [1, 0.4]);
  });

  test('a text with nothing to say still starts and ends', () async {
    await engine.prepare(meena, 0.5);
    await engine.enqueue('   ');
    await settle();
    expect(maker.made.single.$2, '');
    clips.play(0);
    await settle();
    expect(events.whereType<SpeechStarted>(), hasLength(1));
    expect(events.whereType<SpeechDone>(), hasLength(1));
  });

  test('stop clears everything and drops speech still being made', () async {
    await engine.prepare(meena, 0.5);
    maker.hold = Completer();
    await engine.enqueue('One. Two.');
    await settle();
    await engine.stop();
    await settle();
    expect(events.last, isA<SpeechCancelled>());
    maker.hold!.complete();
    maker.hold = null;
    await settle();
    expect(clips.queued, isEmpty);
    expect(dir.listSync(), isEmpty);
    // The next reading is made, though the old piece was still in work.
    await engine.prepare(meena, 0.5);
    await engine.enqueue('Again.');
    await settle();
    expect(clips.queued, hasLength(1));
  });

  test('played pieces are deleted', () async {
    await engine.prepare(meena, 0.5);
    await engine.enqueue('One.');
    await settle();
    final path = clips.queued.single.$1;
    expect(File(path).existsSync(), isTrue);
    clips
      ..start(0)
      ..end(0);
    expect(File(path).existsSync(), isFalse);
  });

  test('a failure stops and says so', () async {
    await engine.prepare(meena, 0.5);
    maker.fail = true;
    await engine.enqueue('One.');
    await settle();
    expect(events.last, isA<SpeechFailed>());
  });

  test('the model is freed a minute after speech stops', () {
    fakeAsync((async) {
      fresh();
      engine.prepare(meena, 0.5);
      async.flushMicrotasks();
      engine.enqueue('One.');
      async.flushMicrotasks();
      clips
        ..start(0)
        ..end(0);
      async.elapse(freeAfter - const Duration(seconds: 1));
      expect(maker.frees, 0);
      async.elapse(const Duration(seconds: 2));
      expect(maker.frees, 1);
    });
  });

  test('warm loads the model early and frees it if nothing is read', () {
    fakeAsync((async) {
      fresh();
      engine.warm(ananya.natural!);
      async.flushMicrotasks();
      expect(maker.loads, [ananya.id]);
      async.elapse(warmFor - const Duration(seconds: 1));
      expect(maker.frees, 0);
      async.elapse(const Duration(seconds: 2));
      expect(maker.frees, 1);
    });
  });

  test('reading after warm keeps the model until speech stops', () {
    fakeAsync((async) {
      fresh();
      engine.warm(meena.natural!);
      async.flushMicrotasks();
      engine.prepare(meena, 0.5);
      async.flushMicrotasks();
      engine.enqueue('One.');
      async.flushMicrotasks();
      async.elapse(warmFor * 2);
      expect(maker.frees, 0);
      clips
        ..start(0)
        ..end(0);
      async.elapse(freeAfter + const Duration(seconds: 1));
      expect(maker.frees, 1);
    });
  });

  test('a new reading before then keeps the model', () {
    fakeAsync((async) {
      fresh();
      engine.prepare(meena, 0.5);
      async.flushMicrotasks();
      engine.enqueue('One.');
      async.flushMicrotasks();
      clips
        ..start(0)
        ..end(0);
      async.elapse(const Duration(seconds: 30));
      engine.prepare(ananya, 0.5);
      async.elapse(freeAfter);
      expect(maker.frees, 0);
    });
  });

  test('measures how fast speech is made', () async {
    await engine.prepare(meena, 0.5);
    maker.took = const Duration(milliseconds: 1000);
    await engine.enqueue('Twenty letters long.');
    await settle();
    // 2 s of speech in 1 s.
    expect(engine.factors[meena.id], closeTo(2, 0.01));
  });

  test('a sample says started and done', () async {
    await engine.speak(meena, 'வணக்கம்.');
    await settle();
    clips.play(0);
    await settle();
    expect(samples, [isA<SampleStarted>(), isA<SampleDone>()]);
  });

  group('routing', () {
    late FakeEngine phone;
    late RoutingEngine routing;
    final phoneVoice = voice('hi-in-x-local', 'hi-IN');

    setUp(() {
      phone = FakeEngine([phoneVoice]);
      routing = RoutingEngine(phone, engine);
    });

    test('lists the phone voices, then the natural ones', () async {
      final list = await routing.voices();
      expect(list.first, phoneVoice);
      expect(list, hasLength(1 + naturalVoices.length));
    });

    test('reads with the engine of the voice', () async {
      await routing.prepare(meena, 0.5);
      await routing.enqueue('Natural.');
      await settle();
      expect(maker.made.single.$2, 'Natural.');
      expect(phone.queued, isEmpty);

      await routing.prepare(phoneVoice, 0.5);
      await routing.enqueue('Phone.');
      expect(phone.queued, ['Phone.']);
      expect(clips.clears, greaterThan(0));
    });

    test('passes on both engines\' events', () async {
      final got = <SpeechEvent>[];
      routing.speech.listen(got.add);
      phone.say(const SpeechStarted());
      await routing.prepare(meena, 0.5);
      await routing.enqueue('One.');
      await settle();
      clips.start(0);
      await settle();
      expect(got.whereType<SpeechStarted>(), hasLength(2));
    });
  });

  test('speedOfRate reverses engineRate', () {
    for (final p in [TargetPlatform.android, TargetPlatform.iOS]) {
      for (final s in speedSteps) {
        expect(speedOfRate(engineRate(s, p), p), s);
      }
    }
  });

  group('pieces', () {
    test('sentences, Indian full stops included', () {
      const t = 'नमस्ते। आप कैसे हैं? Good.';
      expect(piecesOf(t).map((p) => p.of(t)), [
        'नमस्ते। ',
        'आप कैसे हैं? ',
        'Good.',
      ]);
    });

    test('long sentences cut at a comma or space', () {
      final t =
          '${List.filled(40, 'word').join(' ')}, ${List.filled(10, 'x').join(' ')}.';
      final ps = piecesOf(t, max: 100);
      expect(ps.every((p) => p.end - p.start <= 100), isTrue);
      expect(ps.map((p) => p.of(t)).join(), t);
      expect(ps.first.of(t), endsWith(' '));
    });

    test('a word longer than a piece is cut', () {
      final t = 'x' * 250;
      expect(piecesOf(t, max: 100).map((p) => p.end - p.start), [100, 100, 50]);
    });

    test('after a short first piece, pieces grow slowly', () {
      final t = 'x' * 400;
      final ps = piecesOf(t, first: 24).map((p) => p.end - p.start).toList();
      expect(ps.take(5), [24, 32, 42, 55, 72]);
      expect(ps.every((n) => n <= pieceLength), isTrue);
      for (var i = 1; i < ps.length - 1; i++) {
        expect(ps[i], lessThanOrEqualTo((ps[i - 1] * pieceGrowth).ceil()));
      }
    });

    test('wordStart', () {
      expect(wordStart('one two three', 6), 4);
      expect(wordStart('one two three', 4), 4);
      expect(wordStart('one', 0), 0);
    });
  });
}
