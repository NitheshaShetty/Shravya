// Sharing the speaker with calls, alarms and other apps (ST-15 plan 3.1,
// 3.3). The app asks for the sound before reading and hears when something
// else needs it. The real one wraps `audio_session`; tests use a fake.
import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Something happened to the sound.
sealed class Interruption {
  const Interruption();
}

/// Something else needs the sound: for a while (a call, an alarm, a
/// navigation prompt), or [lasting] (another app plays music).
final class InterruptionBegan extends Interruption {
  const InterruptionBegan({required this.lasting});
  final bool lasting;

  @override
  bool operator ==(Object other) =>
      other is InterruptionBegan && other.lasting == lasting;

  @override
  int get hashCode => lasting.hashCode;

  @override
  String toString() => 'InterruptionBegan(lasting: $lasting)';
}

/// It ended; [resume] says whether the phone suggests going on.
final class InterruptionEnded extends Interruption {
  const InterruptionEnded({required this.resume});
  final bool resume;

  @override
  bool operator ==(Object other) =>
      other is InterruptionEnded && other.resume == resume;

  @override
  int get hashCode => resume.hashCode;

  @override
  String toString() => 'InterruptionEnded(resume: $resume)';
}

/// Headphones were unplugged or Bluetooth went away (spec 4.5.3).
final class BecameNoisy extends Interruption {
  const BecameNoisy();

  @override
  bool operator ==(Object other) => other is BecameNoisy;

  @override
  int get hashCode => 0;

  @override
  String toString() => 'BecameNoisy()';
}

abstract class AudioFocus {
  /// Asks for the sound before reading; false if the phone said no (a call
  /// is on).
  Future<bool> take();

  /// Gives it back after a stop or the end.
  Future<void> release();

  Stream<Interruption> get events;
}

/// Used where the phone side is missing (tests that don't care).
class NoAudioFocus implements AudioFocus {
  const NoAudioFocus();

  @override
  Future<bool> take() async => true;

  @override
  Future<void> release() async {}

  @override
  Stream<Interruption> get events => const Stream.empty();
}

final audioFocusProvider = Provider<AudioFocus>((ref) => const NoAudioFocus());

/// `audio_session`'s event as an [Interruption].
///
/// Android says at the start whether a loss is short (`pause`) or lasting
/// (`unknown`, with no end to follow). iOS always begins with `unknown` and
/// decides at the end (`pause` means "should resume"), so on iOS a begin is
/// treated as short and the end decides.
Interruption interruptionFrom(AudioInterruptionEvent e, {required bool ios}) {
  if (e.begin) {
    return InterruptionBegan(
      lasting: !ios && e.type == AudioInterruptionType.unknown,
    );
  }
  return InterruptionEnded(resume: e.type != AudioInterruptionType.unknown);
}

/// The real one.
class SessionAudioFocus implements AudioFocus {
  SessionAudioFocus({TargetPlatform? platform})
    : _ios = (platform ?? defaultTargetPlatform) == TargetPlatform.iOS;

  final bool _ios;
  final _events = StreamController<Interruption>.broadcast();
  Future<AudioSession>? _session;

  Future<AudioSession> _ready() => _session ??= () async {
    final s = await AudioSession.instance;
    // Spoken audio; a "duck" arrives as a pause (spec 4.5.4).
    await s.configure(const AudioSessionConfiguration.speech());
    s.interruptionEventStream.listen(
      (e) => _events.add(interruptionFrom(e, ios: _ios)),
    );
    s.becomingNoisyEventStream.listen((_) => _events.add(const BecameNoisy()));
    return s;
  }();

  @override
  Future<bool> take() async {
    try {
      return await (await _ready()).setActive(true);
    } on Object {
      return true; // Read anyway: better than silence over a phone quirk.
    }
  }

  @override
  Future<void> release() async {
    try {
      await (await _ready()).setActive(false);
    } on Object {
      // Nothing to do.
    }
  }

  @override
  Stream<Interruption> get events {
    unawaited(_ready().then((_) {}, onError: (_) {}));
    return _events.stream;
  }
}
