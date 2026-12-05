// ST-15 B1: the audio_service handler turns the phone's presses into
// commands and shows the right controls.
import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/l10n/app_localizations_en.dart';
import 'package:shravya/src/background/media_controls.dart';

void main() {
  final labels = MediaLabels.of(AppLocalizationsEn());
  late ShravyaAudioHandler h;
  late List<MediaCommand> got;

  setUp(() {
    h = ShravyaAudioHandler(labels);
    got = [];
    h.commands.listen(got.add);
  });

  const info = MediaInfo(
    title: 'Q3 Product Spec',
    line: '2. Market · Page 3 of 12',
    playing: true,
  );

  test('each press becomes the right command', () async {
    await h.play();
    await h.pause();
    await h.rewind();
    await h.skipToPrevious();
    await h.fastForward();
    await h.skipToNext();
    await h.stop();
    await h.onTaskRemoved();
    await h.onNotificationDeleted();
    await pumpEventQueue();
    expect(got, [
      MediaCommand.play,
      MediaCommand.pause,
      MediaCommand.back,
      MediaCommand.back,
      MediaCommand.forward,
      MediaCommand.forward,
      MediaCommand.stop,
      MediaCommand.stop,
      MediaCommand.stop,
    ]);
  });

  test('a headset: one press plays or pauses, two and three skip', () async {
    // audio_service's own click(): one press toggles, two is next, three
    // is previous.
    await h.click(MediaButton.media); // not playing yet: play
    h.show(info); // now playing
    await h.click(MediaButton.media); // pause
    await h.click(MediaButton.next);
    await h.click(MediaButton.previous);
    await pumpEventQueue();
    expect(got, [
      MediaCommand.play,
      MediaCommand.pause,
      MediaCommand.forward,
      MediaCommand.back,
    ]);
  });

  test('show: the lines, the four buttons, playing', () {
    h.show(info);
    final item = h.mediaItem.value!;
    expect(item.title, 'Q3 Product Spec');
    expect(item.artist, '2. Market · Page 3 of 12');
    expect(item.duration, isNull); // no progress bar (spec 4.2)
    final s = h.playbackState.value;
    expect(s.playing, isTrue);
    expect(s.processingState, AudioProcessingState.ready);
    expect(s.controls.map((c) => c.action), [
      MediaAction.rewind,
      MediaAction.pause,
      MediaAction.fastForward,
      MediaAction.stop,
    ]);
    expect(s.controls.map((c) => c.label), [
      'Back 15 seconds',
      'Pause',
      'Forward 15 seconds',
      'Stop reading',
    ]);
    expect(s.androidCompactActionIndices, [0, 1, 2]);
  });

  test('show paused: Play in place of Pause', () {
    h.show(
      const MediaInfo(title: 'T', line: 'Page 1 of 2', playing: false),
    );
    final s = h.playbackState.value;
    expect(s.playing, isFalse);
    expect(s.controls[1].action, MediaAction.play);
    expect(s.controls[1].label, 'Play');
  });

  test('clear leaves nothing playing', () {
    h.show(info);
    h.clear();
    expect(h.mediaItem.value, isNull);
    expect(h.playbackState.value.playing, isFalse);
    expect(h.playbackState.value.processingState, AudioProcessingState.idle);
  });

  test('the settings: 15-second steps, swipeable when paused', () {
    final c = mediaConfig(AppLocalizationsEn());
    expect(c.rewindInterval, const Duration(seconds: 15));
    expect(c.fastForwardInterval, const Duration(seconds: 15));
    expect(c.androidStopForegroundOnPause, isTrue);
    expect(c.androidNotificationChannelName, 'Reading');
  });
}
