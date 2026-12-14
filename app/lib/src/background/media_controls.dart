// The phone's media controls (ST-15 plan 3.1): the media notification and
// the lock screen on Android, Now Playing and the lock screen on iOS, and
// headset buttons. The app talks to them through [MediaControls]; the real
// one is an `audio_service` handler, tests use a fake.
import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../player/jumps.dart' show skipSeconds;

/// What the media controls show.
@immutable
class MediaInfo {
  const MediaInfo({
    required this.title,
    required this.line,
    required this.playing,
    this.waiting = false,
  });

  /// The document title.
  final String title;

  /// "2. Market · Page 3 of 12", or "Page 3 of 12" (spec 4.2).
  final String line;

  /// Playing (the button shows Pause), or paused (it shows Play).
  final bool playing;

  /// Paused by a short interruption (a notification sound, a call) and
  /// going on by itself after it: shown as waiting, with Pause, so Android
  /// keeps the background service. Android 12 doesn't let an app in the
  /// background start it again, and without it the app is slowed and then
  /// stopped (ST-29 D2, seen on the Nord).
  final bool waiting;

  @override
  bool operator ==(Object other) =>
      other is MediaInfo &&
      other.title == title &&
      other.line == line &&
      other.playing == playing &&
      other.waiting == waiting;

  @override
  int get hashCode => Object.hash(title, line, playing, waiting);

  @override
  String toString() =>
      'MediaInfo($title | $line | playing: $playing | waiting: $waiting)';
}

/// A press on the media controls or a headset (spec 4.3, 4.4).
enum MediaCommand { play, pause, back, forward, stop }

abstract class MediaControls {
  /// Shows (or updates) the media controls.
  void show(MediaInfo info);

  /// Removes them (spec 4.6).
  void clear();

  Stream<MediaCommand> get commands;

  /// False for the do-nothing fallback: then reading pauses when the app
  /// is hidden, as before ST-15 (plan 3.5).
  bool get works;
}

/// Used when the media service could not start, and in tests that don't
/// care.
class NoMediaControls implements MediaControls {
  const NoMediaControls();

  @override
  void show(MediaInfo info) {}

  @override
  void clear() {}

  @override
  Stream<MediaCommand> get commands => const Stream.empty();

  @override
  bool get works => false;
}

final mediaControlsProvider = Provider<MediaControls>(
  (ref) => const NoMediaControls(),
);

/// The button names TalkBack reads in the notification: the player's own.
@immutable
class MediaLabels {
  const MediaLabels({
    required this.back,
    required this.play,
    required this.pause,
    required this.forward,
    required this.stop,
  });

  MediaLabels.of(AppLocalizations l)
    : back = l.playerBack(skipSeconds),
      play = l.readingPlay,
      pause = l.readingPause,
      forward = l.playerForward(skipSeconds),
      stop = l.readingStopLabel;

  final String back;
  final String play;
  final String pause;
  final String forward;
  final String stop;
}

/// The settings for `AudioService.init` (plan 3.1, 3.4).
AudioServiceConfig mediaConfig(AppLocalizations l) => AudioServiceConfig(
  androidNotificationChannelId: 'app.shravya.reading',
  androidNotificationChannelName: l.mediaChannel,
  // Paused, the notification can be swiped away (spec 4.6).
  androidStopForegroundOnPause: true,
  rewindInterval: const Duration(seconds: skipSeconds),
  fastForwardInterval: const Duration(seconds: skipSeconds),
);

/// The real controls: an `audio_service` handler.
class ShravyaAudioHandler extends BaseAudioHandler implements MediaControls {
  ShravyaAudioHandler(this.labels);

  final MediaLabels labels;
  final _commands = StreamController<MediaCommand>.broadcast();

  @override
  bool get works => true;

  @override
  Stream<MediaCommand> get commands => _commands.stream;

  @override
  void show(MediaInfo info) {
    mediaItem.add(
      MediaItem(id: 'shravya-reading', title: info.title, artist: info.line),
    );
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl(
            androidIcon: 'drawable/audio_service_fast_rewind',
            label: labels.back,
            action: MediaAction.rewind,
          ),
          info.playing || info.waiting
              ? MediaControl(
                  androidIcon: 'drawable/audio_service_pause',
                  label: labels.pause,
                  action: MediaAction.pause,
                )
              : MediaControl(
                  androidIcon: 'drawable/audio_service_play_arrow',
                  label: labels.play,
                  action: MediaAction.play,
                ),
          MediaControl(
            androidIcon: 'drawable/audio_service_fast_forward',
            label: labels.forward,
            action: MediaAction.fastForward,
          ),
          MediaControl(
            androidIcon: 'drawable/audio_service_stop',
            label: labels.stop,
            action: MediaAction.stop,
          ),
        ],
        androidCompactActionIndices: const [0, 1, 2],
        processingState: info.waiting
            ? AudioProcessingState.buffering
            : AudioProcessingState.ready,
        playing: info.playing || info.waiting,
      ),
    );
  }

  @override
  void clear() {
    playbackState.add(
      PlaybackState(processingState: AudioProcessingState.idle),
    );
    mediaItem.add(null);
  }

  @override
  Future<void> play() async => _commands.add(MediaCommand.play);

  @override
  Future<void> pause() async => _commands.add(MediaCommand.pause);

  @override
  Future<void> stop() async => _commands.add(MediaCommand.stop);

  // Next and previous are 15 seconds too (spec Q2).
  @override
  Future<void> rewind() async => _commands.add(MediaCommand.back);

  @override
  Future<void> skipToPrevious() async => _commands.add(MediaCommand.back);

  @override
  Future<void> fastForward() async => _commands.add(MediaCommand.forward);

  @override
  Future<void> skipToNext() async => _commands.add(MediaCommand.forward);

  // Swiped away from the recent apps, or the paused notification swiped
  // away (spec 4.6).
  @override
  Future<void> onTaskRemoved() async => _commands.add(MediaCommand.stop);

  @override
  Future<void> onNotificationDeleted() async =>
      _commands.add(MediaCommand.stop);
}
