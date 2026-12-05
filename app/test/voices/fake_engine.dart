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
  int stops = 0;
  final _events = StreamController<SampleEvent>.broadcast();

  @override
  Stream<SampleEvent> get events => _events.stream;

  /// Sends an event as the engine would.
  void emit(SampleEvent e) => _events.add(e);

  @override
  Future<List<RawVoice>> voices() async {
    listCalls++;
    if (listError case final e?) throw e;
    return list;
  }

  @override
  Future<RawVoice?> phoneDefault() async => defaultVoice;

  @override
  Future<void> speak(RawVoice voice, String text) async {
    spoken.add((voice, text));
    if (autoStart) emit(const SampleStarted());
  }

  @override
  Future<void> stop() async {
    stops++;
  }
}
