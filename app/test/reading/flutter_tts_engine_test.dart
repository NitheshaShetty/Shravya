// The real engine over `flutter_tts`: handler calls become events, and the
// right calls are made for samples and reading (ST-13 task B1, plan 3.3).
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shravya/src/voices/voice_engine.dart';

import '../voices/fake_engine.dart';

/// Records calls and keeps the handlers, so a test can play the engine.
class FakeTts extends Fake implements FlutterTts {
  final calls = <String>[];
  late VoidCallback onStart, onDone, onCancel;
  late ProgressHandler onProgress;
  late ErrorHandler onError;

  @override
  void setStartHandler(VoidCallback callback) => onStart = callback;
  @override
  void setCompletionHandler(VoidCallback callback) => onDone = callback;
  @override
  void setCancelHandler(VoidCallback callback) => onCancel = callback;
  @override
  void setProgressHandler(ProgressHandler callback) => onProgress = callback;
  @override
  void setErrorHandler(ErrorHandler handler) => onError = handler;

  @override
  Future<dynamic> stop() async => calls.add('stop');
  @override
  Future<dynamic> setQueueMode(int queueMode) async =>
      calls.add('queue $queueMode');
  @override
  Future<dynamic> setVoice(Map<String, String> voice) async =>
      calls.add('voice ${voice['name']}');
  @override
  Future<dynamic> setSpeechRate(double rate) async => calls.add('rate $rate');
  @override
  Future<dynamic> setVolume(double volume) async => calls.add('volume $volume');
  @override
  Future<dynamic> speak(String text, {bool focus = false}) async =>
      calls.add('speak $text');

  /// What `getDefaultEngine` gives, or throws when it is an error.
  Object? engine;
  @override
  Future<dynamic> get getDefaultEngine async {
    if (engine is Exception) throw engine!;
    return engine;
  }
}

void main() {
  final aditi = voice('Aditi', 'en-IN', name: 'Aditi');

  test('handler calls become sample and reading events', () async {
    final tts = FakeTts();
    final engine = FlutterTtsEngine(tts, TargetPlatform.android);
    final samples = <SampleEvent>[];
    final speech = <SpeechEvent>[];
    engine.events.listen(samples.add);
    engine.speech.listen(speech.add);
    tts.onStart();
    tts.onProgress('Hello there.', 6, 11, 'there');
    tts.onDone();
    tts.onCancel();
    tts.onError('Error from TextToSpeech (speak) - -7');
    tts.onError('Error from TextToSpeech (speak) - -3');
    await Future<void>.delayed(Duration.zero);
    expect(samples.map((e) => e.runtimeType), [
      SampleStarted,
      SampleDone,
      SampleDone,
      SampleFailed,
      SampleFailed,
    ]);
    expect(speech[0], isA<SpeechStarted>());
    final word = speech[1] as SpeechWord;
    expect((word.text, word.start, word.end), ('Hello there.', 6, 11));
    expect(speech[2], isA<SpeechDone>());
    expect(speech[3], isA<SpeechCancelled>());
    expect((speech[4] as SpeechFailed).network, isTrue);
    expect((speech[5] as SpeechFailed).network, isFalse);
  });

  test('Android: reading queues; a sample replaces the queue', () async {
    final tts = FakeTts();
    final engine = FlutterTtsEngine(tts, TargetPlatform.android);
    await engine.prepare(aditi, 0.625);
    await engine.enqueue('One.');
    await engine.enqueue('Two.');
    expect(tts.calls, [
      'stop',
      'queue 1',
      'voice Aditi',
      'rate 0.625',
      'speak One.',
      'speak Two.',
    ]);
    tts.calls.clear();
    await engine.speak(aditi, 'Hello.', rate: 0.5);
    expect(tts.calls, [
      'stop',
      'queue 0',
      'voice Aditi',
      'rate 0.5',
      'speak Hello.',
    ]);
  });

  test('iOS has no queue mode: it always queues', () async {
    final tts = FakeTts();
    final engine = FlutterTtsEngine(tts, TargetPlatform.iOS);
    await engine.prepare(aditi, 0.5);
    await engine.speak(aditi, 'Hello.');
    expect(tts.calls.where((c) => c.startsWith('queue')), isEmpty);
    expect(tts.calls.last, 'speak Hello.');
  });

  test('ST-19: the volume is set only when it changes', () async {
    final tts = FakeTts();
    final engine = FlutterTtsEngine(tts, TargetPlatform.android);
    await engine.prepare(aditi, 0.5);
    tts.calls.clear();
    await engine.enqueue('One.');
    await engine.enqueue('Two.', volume: 0.5);
    await engine.enqueue('Three.', volume: 0.5);
    await engine.enqueue('Four.');
    expect(tts.calls, [
      'speak One.',
      'volume 0.5',
      'speak Two.',
      'speak Three.',
      'volume 1.0',
      'speak Four.',
    ]);
  });

  test('ST-19: a sample after a fade has the normal volume', () async {
    final tts = FakeTts();
    final engine = FlutterTtsEngine(tts, TargetPlatform.android);
    await engine.prepare(aditi, 0.5);
    await engine.enqueue('One.', volume: 0.2);
    tts.calls.clear();
    await engine.speak(aditi, 'Hello.');
    expect(tts.calls, contains('volume 1.0'));
    expect(tts.calls.last, 'speak Hello.');
  });

  group('ST-26: the default engine', () {
    test("Android: the engine's package name", () async {
      final tts = FakeTts()..engine = 'com.google.android.tts';
      final engine = FlutterTtsEngine(tts, TargetPlatform.android);
      expect(await engine.defaultEngine(), 'com.google.android.tts');
    });

    test('Android: null when the engine says nothing or fails', () async {
      for (final answer in [null, '', Exception('no engine')]) {
        final tts = FakeTts()..engine = answer;
        final engine = FlutterTtsEngine(tts, TargetPlatform.android);
        expect(await engine.defaultEngine(), isNull, reason: '$answer');
      }
    });

    test('iOS: always null, the engine is not asked', () async {
      final tts = FakeTts()..engine = 'com.google.android.tts';
      final engine = FlutterTtsEngine(tts, TargetPlatform.iOS);
      expect(await engine.defaultEngine(), isNull);
    });
  });
}
