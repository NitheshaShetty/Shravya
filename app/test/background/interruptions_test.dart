// ST-15 C2: the interruption rules, one test per row of plan 3.3.
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/background/audio_focus.dart';
import 'package:shravya/src/background/interruptions.dart';

const short = InterruptionBegan(lasting: false);
const lasting = InterruptionBegan(lasting: true);
const endResume = InterruptionEnded(resume: true);
const endNo = InterruptionEnded(resume: false);

void main() {
  late InterruptionRules r;
  setUp(() => r = InterruptionRules());

  InterruptionAction playing(Interruption e) =>
      r.on(e, playing: true, paused: false);
  InterruptionAction paused(Interruption e) =>
      r.on(e, playing: false, paused: true);

  test('a call while playing: pause, then play when it ends', () {
    expect(playing(short), InterruptionAction.pause);
    expect(r.resumeAfter, isTrue);
    expect(paused(endResume), InterruptionAction.play);
    expect(r.resumeAfter, isFalse);
  });

  test('another app plays for good: pause, never play', () {
    expect(playing(lasting), InterruptionAction.pause);
    expect(r.resumeAfter, isFalse);
    expect(paused(endResume), InterruptionAction.none);
  });

  test('a call while paused (by the user): nothing, and stays paused', () {
    expect(paused(short), InterruptionAction.none);
    expect(paused(endResume), InterruptionAction.none);
  });

  test('a call while idle or finished: nothing', () {
    expect(r.on(short, playing: false, paused: false), InterruptionAction.none);
    expect(
      r.on(endResume, playing: false, paused: false),
      InterruptionAction.none,
    );
  });

  test('ended, and the phone says not to resume: nothing', () {
    playing(short);
    expect(paused(endNo), InterruptionAction.none);
    expect(r.resumeAfter, isFalse);
  });

  test('headphones out: pause, never play', () {
    expect(playing(const BecameNoisy()), InterruptionAction.pause);
    expect(paused(endResume), InterruptionAction.none);
  });

  test('headphones out while paused: nothing', () {
    expect(paused(const BecameNoisy()), InterruptionAction.none);
  });

  test('the user acts during the call: nothing resumes', () {
    playing(short);
    r.userActed();
    expect(paused(endResume), InterruptionAction.none);
  });

  test('the user played again during the call: nothing to do', () {
    playing(short);
    // The user pressed Play: reading plays, the rules are told.
    r.userActed();
    expect(playing(endResume), InterruptionAction.none);
  });

  test('two in a row (an alarm during a call): play after the last', () {
    expect(playing(short), InterruptionAction.pause);
    expect(paused(short), InterruptionAction.none);
    expect(paused(endResume), InterruptionAction.none);
    expect(paused(endResume), InterruptionAction.play);
  });

  test('finished meanwhile: nothing resumes', () {
    playing(short);
    // The end of the scope was reached, so reading is finished.
    r.userActed();
    expect(
      r.on(endResume, playing: false, paused: false),
      InterruptionAction.none,
    );
  });

  test('a lasting loss ends the count: a new start begins afresh', () {
    playing(short);
    paused(lasting);
    r.reset();
    expect(playing(short), InterruptionAction.pause);
    expect(paused(endResume), InterruptionAction.play);
  });

  test('a stray end with nothing open: nothing', () {
    expect(paused(endResume), InterruptionAction.none);
  });
}
