// Fakes for the natural voices' maker and player (ST-29).
import 'dart:async';
import 'dart:io';

import 'package:shravya/src/natural/catalog.dart';
import 'package:shravya/src/natural/clip_player.dart';
import 'package:shravya/src/natural/synth_worker.dart';

/// Makes "speech" of one second per 10 letters, in [took] each, unless
/// [hold] keeps it waiting.
class FakeMaker implements SpeechMaker {
  final made = <(String voice, String text, double speed)>[];
  Duration took = const Duration(milliseconds: 500);
  int frees = 0;
  bool fail = false;
  Completer<void>? hold;

  /// When set, each piece takes its length divided by this to make.
  double? pace;

  @override
  Future<MadeSpeech> make(
    NaturalVoice voice,
    String text,
    double speed,
    String path,
  ) async {
    if (hold case final h?) await h.future;
    if (fail) throw StateError('model');
    made.add((voice.id, text, speed));
    File(path).writeAsStringSync('wav');
    final ms = text.isEmpty ? 100 : text.length * 100;
    final p = pace;
    return MadeSpeech(
      length: Duration(milliseconds: ms),
      took: p == null ? took : Duration(microseconds: (ms * 1000 / p).round()),
    );
  }

  @override
  Future<void> free() async => frees++;

  /// The voices loaded early, in order.
  final loads = <String>[];

  @override
  Future<void> load(NaturalVoice voice) async => loads.add(voice.id);
}

class FakeClips implements ClipPlayer {
  final queued = <(String, int)>[];
  final volumes = <double>[];
  int clears = 0;
  @override
  Duration position = Duration.zero;
  final _events = StreamController<ClipEvent>.broadcast(sync: true);

  @override
  Future<void> add(String path, int clip) async => queued.add((path, clip));

  @override
  Stream<ClipEvent> get events => _events.stream;

  @override
  Future<void> setVolume(double volume) async => volumes.add(volume);

  @override
  Future<void> clear() async {
    clears++;
    queued.clear();
    played = 0;
  }

  /// Clips started so far (since the last clear).
  int played = 0;

  /// Plays the next queued clip through.
  bool playNext() {
    if (played >= queued.length) return false;
    play(played++);
    return true;
  }

  void start(int i) => _events.add(ClipStarted(queued[i].$2));
  void end(int i) => _events.add(ClipEnded(queued[i].$2));

  /// Starts and ends clip [i].
  void play(int i) => this
    ..start(i)
    ..end(i);
}
