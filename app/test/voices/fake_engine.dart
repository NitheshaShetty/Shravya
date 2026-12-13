// A speech engine for tests: a fixed voice list, and a record of what it
// was asked to say (ST-12 task A1).
import 'dart:async';

import 'package:shravya/src/voices/voice_engine.dart';

RawVoice voice(
  String id,
  String locale, {
  String? name,
  String? quality,
  bool needsInternet = false,
}) => RawVoice(
  id: id,
  engineName: name ?? id,
  locale: locale,
  quality: quality,
  needsInternet: needsInternet,
);

class FakeEngine implements VoiceEngine {
  FakeEngine(this.list, {this.defaultVoice, this.autoStart = true});

  List<RawVoice> list;
  RawVoice? defaultVoice;

  /// Report "started" as soon as a sample is asked for.
  bool autoStart;

  /// Fail the voice list with this error.
  Object? listError;

  int listCalls = 0;
  final spoken = <(RawVoice, String)>[];
  final rates = <double?>[];
  int stops = 0;
  final _events = StreamController<SampleEvent>.broadcast();
  final _speech = StreamController<SpeechEvent>.broadcast();

  /// The reading set-ups, and the texts queued since the last one.
  final prepared = <(RawVoice, double)>[];
  final queued = <String>[];

  /// The volume of each text in [queued].
  final volumes = <double>[];

  @override
  Stream<SampleEvent> get events => _events.stream;

  @override
  Stream<SpeechEvent> get speech => _speech.stream;

  /// Sends an event as the engine would.
  void emit(SampleEvent e) => _events.add(e);

  /// Sends a reading event as the engine would.
  void say(SpeechEvent e) => _speech.add(e);

  @override
  Future<List<RawVoice>> voices() async {
    listCalls++;
    if (listError case final e?) throw e;
    return list;
  }

  @override
  Future<RawVoice?> phoneDefault() async => defaultVoice;

  /// The default engine's package name (ST-26).
  String? engine = 'com.google.android.tts';

  @override
  Future<String?> defaultEngine() async => engine;

  @override
  Future<void> speak(RawVoice voice, String text, {double? rate}) async {
    spoken.add((voice, text));
    rates.add(rate);
    if (autoStart) emit(const SampleStarted());
  }

  @override
  Future<void> stop() async {
    stops++;
  }

  @override
  Future<void> prepare(RawVoice voice, double rate) async {
    prepared.add((voice, rate));
    queued.clear();
    volumes.clear();
  }

  @override
  Future<void> enqueue(String text, {double volume = 1}) async {
    queued.add(text);
    volumes.add(volume);
  }
}
