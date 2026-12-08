// ST-19 B1: the sleep timer, in fake time.
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/go_to/go_to.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/resume/kept_document.dart';
import 'package:shravya/src/sleep/sleep_sheet.dart';
import 'package:shravya/src/sleep/sleep_timer.dart';
import 'package:shravya/src/voices/voice_engine.dart';

import '../go_to/go_to_test.dart' show Bench;

void main() {
  late Bench b;
  late FakeAsync time;

  void settle() => time.elapse(Duration.zero);
  void wait(int seconds) => time.elapse(Duration(seconds: seconds));
  void say(SpeechEvent e) {
    b.engine.say(e);
    settle();
  }

  void run(Future<void> Function() f) {
    f();
    settle();
  }

  SleepTimer timer() => b.c.read(sleepTimerProvider.notifier);
  SleepState sleep() => b.c.read(sleepTimerProvider);

  /// A sentence of the first chunk: the next one.
  void secondSentence() {
    final text = b.engine.queued.first;
    final at = text.indexOf('. ') + 2;
    say(SpeechWord(text, at, at + 3));
  }

  void inTime(String name, void Function() body) => test(name, () {
    fakeAsync((async) {
      time = async;
      b = Bench();
      b.c.listen(sleepTimerProvider, (_, _) {});
      settle();
      body();
      b.c.dispose();
      settle();
    });
  });

  void play() {
    b.play();
    time.elapse(const Duration(milliseconds: 1));
    settle();
    expect(b.state.status, ReadingStatus.playing);
  }

  void resume() {
    run(b.ctl.play);
    say(const SpeechStarted());
    expect(b.state.status, ReadingStatus.playing);
  }

  inTime('counts only while reading', () {
    timer().set(const SleepMinutes(15));
    wait(60);
    expect(sleep().left, const Duration(minutes: 15), reason: 'before Play');
    play();
    wait(60);
    expect(sleep().left, const Duration(minutes: 14));
    run(b.ctl.pause);
    wait(600);
    expect(sleep().left, const Duration(minutes: 14), reason: 'paused');
    resume();
    wait(60);
    expect(sleep().left, const Duration(minutes: 13));
    run(() => b.goTo.go(const PageGoTo(7)));
    say(const SpeechStarted());
    wait(60);
    expect(sleep().left, const Duration(minutes: 12), reason: 'after a Go to');
  });

  inTime('fades in the last 30 s, then pauses and is off', () {
    play();
    timer().set(const SleepMinutes(1));
    wait(29);
    expect(b.ctl.fading, isFalse);
    wait(1);
    expect(b.ctl.fading, isTrue);
    secondSentence();
    final from = b.state.position!;
    say(const SpeechStarted());
    expect(b.engine.volumes.single, closeTo(0.8, 0.03));
    wait(15);
    say(const SpeechDone());
    say(const SpeechStarted());
    expect(b.engine.volumes.last, closeTo(0.5, 0.03));
    wait(16);
    expect(b.state.status, ReadingStatus.playing, reason: 'sentence not over');
    expect(sleep().left, Duration.zero);
    say(const SpeechDone());
    expect(b.state.status, ReadingStatus.paused);
    expect(b.state.position!.block, from.block);
    expect(b.state.position!.offset, from.offset);
    expect(sleep(), const SleepState());
    resume();
    expect(b.engine.volumes, [1, 1, 1]);
    wait(120);
    expect(b.state.status, ReadingStatus.playing);
  });

  inTime('a sentence that does not end is cut after 15 s', () {
    play();
    timer().set(const SleepMinutes(1));
    wait(74);
    expect(b.state.status, ReadingStatus.playing);
    wait(1);
    expect(b.state.status, ReadingStatus.paused);
    expect(sleep().choice, isNull);
  });

  inTime('a pause in the fade: the fade starts again after Play', () {
    play();
    timer().set(const SleepMinutes(1));
    wait(40);
    secondSentence();
    say(const SpeechStarted());
    run(b.ctl.pause);
    expect(sleep().left, const Duration(seconds: 20));
    resume();
    expect(b.engine.volumes, [1, 1, 1]);
    wait(1);
    expect(b.ctl.fading, isTrue);
  });

  inTime('a pause after the time is up turns it off', () {
    play();
    timer().set(const SleepMinutes(1));
    wait(65);
    run(b.ctl.pause);
    expect(sleep().choice, isNull);
  });

  inTime('a new time during the fade: full time, normal volume', () {
    play();
    timer().set(const SleepMinutes(1));
    wait(40);
    secondSentence();
    say(const SpeechStarted());
    timer().set(const SleepMinutes(30));
    settle();
    say(const SpeechStarted());
    expect(sleep().left, const Duration(minutes: 30));
    expect(b.engine.volumes, [1, 1, 1]);
    wait(10);
    expect(sleep().left, const Duration(minutes: 29, seconds: 50));
  });

  inTime('Turn off: reading goes on past the time', () {
    play();
    timer().set(const SleepMinutes(1));
    wait(30);
    timer().turnOff();
    settle();
    expect(b.ctl.fading, isFalse);
    wait(120);
    expect(b.state.status, ReadingStatus.playing);
    expect(sleep().choice, isNull);
  });

  inTime('Stop turns it off', () {
    play();
    timer().set(const SleepMinutes(15));
    run(b.ctl.stop);
    expect(sleep().choice, isNull);
  });

  inTime('the end turns it off', () {
    play();
    timer().set(const SleepSection());
    run(b.ctl.finishNow);
    expect(sleep().choice, isNull);
  });

  inTime('closing or deleting the document turns it off', () {
    play();
    timer().set(const SleepMinutes(15));
    b.c.read(openDocumentProvider.notifier).close();
    settle();
    expect(sleep().choice, isNull);
  });

  inTime('End of section: pauses at the next section, then is off', () {
    play();
    timer().set(const SleepSection());
    for (var i = 0; i < 40 && b.state.status == ReadingStatus.playing; i++) {
      wait(20);
      say(const SpeechDone());
      if (b.state.status == ReadingStatus.playing) say(const SpeechStarted());
    }
    expect(b.state.status, ReadingStatus.paused);
    expect(b.state.position!.page, 6);
    expect(sleep().choice, isNull);
    // Play reads the next section, with no stop kept.
    resume();
    expect(b.state.position!.page, 6);
  });

  test('the minutes typed, and the clock', () {
    expect(sleepMinutesFrom('1'), 1);
    expect(sleepMinutesFrom(' 180 '), 180);
    for (final t in ['', '0', '181', '-5', '1.5', 'ten']) {
      expect(sleepMinutesFrom(t), isNull, reason: t);
    }
    expect(sleepClock(const Duration(seconds: 872)), '14:32');
    expect(sleepClock(const Duration(seconds: 9)), '0:09');
    expect(sleepClock(const Duration(seconds: 3872)), '1:04:32');
  });
}
