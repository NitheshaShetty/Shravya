// Fakes of the phone side for ST-15 tests.
import 'dart:async';

import 'package:shravya/src/background/audio_focus.dart';
import 'package:shravya/src/background/media_controls.dart';
import 'package:shravya/src/background/silence.dart';

class FakeMediaControls implements MediaControls {
  final shown = <MediaInfo>[];
  int cleared = 0;
  final _commands = StreamController<MediaCommand>.broadcast();

  MediaInfo? get last => shown.isEmpty ? null : shown.last;

  /// A press on the lock screen, the notification or a headset.
  void press(MediaCommand c) => _commands.add(c);

  @override
  void show(MediaInfo info) => shown.add(info);

  @override
  void clear() => cleared++;

  @override
  Stream<MediaCommand> get commands => _commands.stream;

  @override
  bool get works => true;
}

class FakeAudioFocus implements AudioFocus {
  FakeAudioFocus({this.granted = true});

  /// What [take] answers.
  bool granted;
  int taken = 0;
  int released = 0;
  final _events = StreamController<Interruption>.broadcast();

  void send(Interruption e) => _events.add(e);

  @override
  Future<bool> take() async {
    taken++;
    return granted;
  }

  @override
  Future<void> release() async => released++;

  @override
  Stream<Interruption> get events => _events.stream;
}

class FakeSilence implements Silence {
  bool on = false;
  int starts = 0;

  @override
  Future<void> start() async {
    on = true;
    starts++;
  }

  @override
  Future<void> stop() async => on = false;
}
