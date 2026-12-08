// The sleep timer (ST-19 spec 4.3 to 4.6, plan 3.4): counts listening time,
// then asks reading to fade and stop, or to stop at the end of the section.
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../preview/preview_controller.dart';
import '../reading/reading_controller.dart';

/// What was chosen in the sheet.
@immutable
sealed class SleepChoice {
  const SleepChoice();
}

final class SleepMinutes extends SleepChoice {
  const SleepMinutes(this.minutes);
  final int minutes;

  @override
  bool operator ==(Object other) =>
      other is SleepMinutes && other.minutes == minutes;

  @override
  int get hashCode => minutes.hashCode;
}

final class SleepSection extends SleepChoice {
  const SleepSection();
}

/// The sheet's fixed times, and the limits of Custom (spec Q4).
const sleepSteps = [15, 30, 45, 60];
const sleepMin = 1;
const sleepMax = 180;

/// The fade starts with this much time left (spec 4.4.1).
const sleepFade = Duration(seconds: 30);

/// The longest wait for a sentence to end once the time is up (4.4.2).
const sleepOver = Duration(seconds: 15);

/// The minutes typed in Custom, or null when they are not valid.
int? sleepMinutesFrom(String text) {
  final n = RegExp(r'^\d+$').hasMatch(text.trim())
      ? int.tryParse(text.trim())
      : null;
  return n != null && n >= sleepMin && n <= sleepMax ? n : null;
}

@immutable
class SleepState {
  const SleepState([this.choice, this.left = Duration.zero]);

  /// Null: off.
  final SleepChoice? choice;

  /// The time left, in whole seconds (a time timer).
  final Duration left;

  @override
  bool operator ==(Object other) =>
      other is SleepState && other.choice == choice && other.left == left;

  @override
  int get hashCode => Object.hash(choice, left);
}

/// `ShravyaApp` keeps it, so it counts with the player closed.
final sleepTimerProvider = NotifierProvider<SleepTimer, SleepState>(
  SleepTimer.new,
);

class SleepTimer extends Notifier<SleepState> {
  Timer? _tick;

  /// Time spent playing since the timer was set.
  Stopwatch _listened = clock.stopwatch();

  ReadingController get _reading => ref.read(readingProvider.notifier);

  @override
  SleepState build() {
    ref.watch(readyImportIdProvider); // Another document: off (spec 4.6).
    _tick?.cancel();
    ref.listen(
      readingProvider.select((s) => s.status),
      (_, status) => _statusChanged(status),
    );
    ref.onDispose(() => _tick?.cancel());
    _reading.onSlept = _off;
    return const SleepState();
  }

  void set(SleepChoice choice) {
    _release();
    _listened = clock.stopwatch();
    switch (choice) {
      case SleepMinutes(:final minutes):
        state = SleepState(choice, Duration(minutes: minutes));
        if (ref.read(readingProvider).status == ReadingStatus.playing) _run();
      case SleepSection():
        state = SleepState(choice);
        _reading.setStopAtSectionEnd(true);
    }
  }

  void turnOff() {
    _release();
    _off();
  }

  /// Stops counting, and gives reading back its normal volume and end.
  void _release() {
    _hold();
    _reading.setStopAtSectionEnd(false);
    unawaited(_reading.stopFade());
  }

  void _off() {
    _hold();
    if (!ref.mounted) return;
    _reading.setStopAtSectionEnd(false);
    state = const SleepState();
  }

  void _hold() {
    _tick?.cancel();
    _tick = null;
    _listened.stop();
  }

  void _run() {
    _listened.start();
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _second());
  }

  void _statusChanged(ReadingStatus status) {
    if (state.choice == null) return;
    switch (status) {
      case ReadingStatus.idle || ReadingStatus.finished:
        _off();
      case ReadingStatus.playing:
        if (state.choice is SleepMinutes) _run();
      case ReadingStatus.paused || ReadingStatus.failed:
        _hold();
        // Paused while the last sentence was ending: the time was up.
        if (state.choice is SleepMinutes && _left <= Duration.zero) _off();
      case ReadingStatus.starting:
        _hold();
    }
  }

  Duration get _left => switch (state.choice) {
    SleepMinutes(:final minutes) =>
      Duration(minutes: minutes) - _listened.elapsed,
    _ => Duration.zero,
  };

  void _second() {
    final left = _left;
    if (left <= -sleepOver) {
      _reading.sleepNow();
      return;
    }
    state = SleepState(
      state.choice,
      Duration(
        seconds: left.isNegative ? 0 : (left.inMilliseconds / 1000).ceil(),
      ),
    );
    if (left <= sleepFade && !_reading.fading) _reading.fadeOut(_level);
  }

  /// The next sentence's volume: 80% down to 20%, null when time is up.
  double? _level() {
    final left = _left;
    if (left <= Duration.zero) return null;
    final part = left.inMilliseconds / sleepFade.inMilliseconds;
    return 0.2 + 0.6 * part.clamp(0.0, 1.0);
  }
}
