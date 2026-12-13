// Phone or natural, by the voice (ST-29 plan 1): reading, samples and the
// voice list talk to this one engine.
import 'dart:async';

import '../voices/voice_engine.dart';

class RoutingEngine implements VoiceEngine {
  RoutingEngine(this.phone, this.natural) {
    for (final e in [phone, natural]) {
      e.events.listen(_events.add);
      e.speech.listen(_speech.add);
    }
  }

  final VoiceEngine phone;
  final VoiceEngine natural;

  /// The engine reading or speaking a sample now.
  VoiceEngine? _current;

  final _events = StreamController<SampleEvent>.broadcast();
  final _speech = StreamController<SpeechEvent>.broadcast();

  VoiceEngine _for(RawVoice voice) =>
      voice.natural == null ? phone : natural;

  /// Switching engines stops the other one first.
  Future<VoiceEngine> _switch(RawVoice voice) async {
    final next = _for(voice);
    final was = _current;
    if (was != null && !identical(was, next)) await was.stop();
    _current = next;
    return next;
  }

  @override
  Stream<SampleEvent> get events => _events.stream;

  @override
  Stream<SpeechEvent> get speech => _speech.stream;

  /// The phone's voices, then the natural ones.
  @override
  Future<List<RawVoice>> voices() async => [
    ...await phone.voices(),
    ...await natural.voices(),
  ];

  @override
  Future<RawVoice?> phoneDefault() => phone.phoneDefault();

  @override
  Future<String?> defaultEngine() => phone.defaultEngine();

  @override
  Future<void> speak(RawVoice voice, String text, {double? rate}) async =>
      (await _switch(voice)).speak(voice, text, rate: rate);

  @override
  Future<void> prepare(RawVoice voice, double rate) async =>
      (await _switch(voice)).prepare(voice, rate);

  @override
  Future<void> enqueue(String text, {double volume = 1}) async =>
      (_current ?? phone).enqueue(text, volume: volume);

  @override
  Future<void> stop() async => (_current ?? phone).stop();
}
