// Plays the pieces of natural speech one after another, without gaps
// (ST-29 plan 3.4), from Shravya's own process.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

/// What happened to a clip.
sealed class ClipEvent {
  const ClipEvent(this.clip);

  /// The number given to [ClipPlayer.add].
  final int clip;
}

final class ClipStarted extends ClipEvent {
  const ClipStarted(super.clip);
}

final class ClipEnded extends ClipEvent {
  const ClipEnded(super.clip);
}

/// A queue of sound files. The real one uses just_audio; tests use a fake.
abstract class ClipPlayer {
  /// Adds the WAV file at [path] after the clips already queued, as clip
  /// [clip]. Playing starts with the first clip and goes on with each one
  /// added, also after the queue ran dry.
  Future<void> add(String path, int clip);

  Stream<ClipEvent> get events;

  /// How far into the clip playing now.
  Duration get position;

  Future<void> setVolume(double volume);

  /// Stops and forgets every clip.
  Future<void> clear();
}

class JustAudioClips implements ClipPlayer {
  AudioPlayer? _player;
  final _events = StreamController<ClipEvent>.broadcast();

  /// Clips in the player's list, oldest first.
  final _list = <int>[];
  int? _playing;
  bool _ranDry = false;

  /// Changes to the player's list, one at a time and never inside one of
  /// its own events: just_audio announces a change from inside the
  /// change, and a second change then fails halfway (seen on the Nord,
  /// 2026-12-14), leaving [_list] and the player's list apart.
  Future<void> _ops = Future.value();

  Future<void> _serial(Future<void> Function() op) {
    final next = _ops.then((_) => op()).catchError((Object e) {
      debugPrint('Shravya clips: $e');
    });
    return _ops = next;
  }

  Future<AudioPlayer> _ready() async {
    if (_player case final p?) return p;
    // The media bridge and the interruption rules own the audio session
    // (ST-15), as for the silent sound.
    final p = AudioPlayer(
      handleInterruptions: false,
      handleAudioSessionActivation: false,
    );
    p.sequenceStateStream.listen((s) {
      final tag = s.currentSource?.tag;
      if (tag is int && tag != _playing && p.playing) _moved(tag);
    });
    p.playerStateStream.listen((s) {
      if (s.processingState == ProcessingState.completed) {
        final last = _playing;
        if (last != null && !_ranDry) {
          _ranDry = true;
          _events.add(ClipEnded(last));
        }
      } else if (s.playing && s.processingState == ProcessingState.ready) {
        final tag = p.sequenceState.currentSource?.tag;
        if (tag is int && tag != _playing) _moved(tag);
      }
    });
    _player = p;
    return p;
  }

  void _moved(int tag) {
    final before = _playing;
    if (before != null && !_ranDry) _events.add(ClipEnded(before));
    _ranDry = false;
    _playing = tag;
    _events.add(ClipStarted(tag));
    unawaited(_serial(_dropPlayed));
  }

  /// Clips before the one playing are removed, so the list stays short.
  Future<void> _dropPlayed() async {
    final p = _player;
    final i = _list.indexOf(_playing ?? -1);
    if (p == null || i <= 0) return;
    await p.removeAudioSourceRange(0, i);
    _list.removeRange(0, i);
  }

  @override
  Future<void> add(String path, int n) {
    return _serial(() async {
      final p = await _ready();
      final source = AudioSource.file(path, tag: n);
      if (_list.isEmpty) {
        await p.setAudioSources([source]);
        _list.add(n);
        unawaited(p.play());
      } else {
        await p.addAudioSource(source);
        _list.add(n);
        if (_ranDry) {
          await p.seek(Duration.zero, index: _list.length - 1);
          unawaited(p.play());
        }
      }
    });
  }

  @override
  Stream<ClipEvent> get events => _events.stream;

  @override
  Duration get position => _player?.position ?? Duration.zero;

  @override
  Future<void> setVolume(double volume) async =>
      (await _ready()).setVolume(volume);

  @override
  Future<void> clear() {
    _playing = null;
    _ranDry = false;
    return _serial(() async {
      final p = _player;
      _list.clear();
      if (p == null) return;
      await p.stop();
      await p.clearAudioSources();
    });
  }
}
