// A silent sound played from Shravya's own process while reading (ST-15
// plan 3.4a). The phone's speech engine plays from its own app, so without
// this Android sends headset keys to whichever app last played sound, and
// iOS may not show Now Playing.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

abstract class Silence {
  Future<void> start();
  Future<void> stop();
}

class NoSilence implements Silence {
  const NoSilence();

  @override
  Future<void> start() async {}

  @override
  Future<void> stop() async {}
}

final silenceProvider = Provider<Silence>((ref) => const NoSilence());

/// One second of silence (`assets/audio/silence.wav`) on repeat.
class LoopedSilence implements Silence {
  AudioPlayer? _player;
  bool _on = false;

  Future<AudioPlayer> _ready() async {
    if (_player != null) return _player!;
    // The bridge and the interruption rules own the audio session.
    final p = AudioPlayer(
      handleInterruptions: false,
      handleAudioSessionActivation: false,
    );
    await p.setAsset('assets/audio/silence.wav');
    await p.setLoopMode(LoopMode.one);
    return _player = p;
  }

  @override
  Future<void> start() async {
    if (_on) return;
    _on = true;
    try {
      final p = await _ready();
      if (_on) unawaited(p.play());
    } on Object {
      _on = false; // Reading goes on; only the headset keys may miss.
    }
  }

  @override
  Future<void> stop() async {
    if (!_on) return;
    _on = false;
    try {
      await _player?.pause();
    } on Object {
      // Nothing to do.
    }
  }
}
