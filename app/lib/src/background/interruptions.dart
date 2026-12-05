// When to pause and when to go on after a call, an alarm, another app or
// unplugged headphones (ST-15 spec 4.5, plan 3.3). Pure logic: the media
// bridge feeds it events and does what it says.
import 'audio_focus.dart';

enum InterruptionAction { none, pause, play }

class InterruptionRules {
  /// Interruptions begun and not ended yet (two in a row: spec 5).
  int _open = 0;

  /// Reading was playing when an interruption paused it, and nothing has
  /// changed that since.
  bool _resumeAfter = false;

  bool get resumeAfter => _resumeAfter;

  /// What to do for [e], with reading [playing] or [paused] now.
  InterruptionAction on(
    Interruption e, {
    required bool playing,
    required bool paused,
  }) {
    switch (e) {
      case InterruptionBegan(lasting: false):
        _open++;
        if (!playing) return InterruptionAction.none;
        _resumeAfter = true;
        return InterruptionAction.pause;
      case InterruptionBegan(lasting: true):
        // Android sends no end for a lasting loss.
        _open = 0;
        _resumeAfter = false;
        return playing ? InterruptionAction.pause : InterruptionAction.none;
      case InterruptionEnded(:final resume):
        if (_open > 0) _open--;
        if (!resume) {
          _resumeAfter = false;
          return InterruptionAction.none;
        }
        if (_open > 0 || !_resumeAfter) return InterruptionAction.none;
        _resumeAfter = false;
        return paused ? InterruptionAction.play : InterruptionAction.none;
      case BecameNoisy():
        _resumeAfter = false;
        return playing ? InterruptionAction.pause : InterruptionAction.none;
    }
  }

  /// The user played, paused, stopped or jumped, or reading finished:
  /// nothing resumes on its own after that.
  void userActed() => _resumeAfter = false;

  /// The sound was asked for again (a new start): old interruptions are
  /// over.
  void reset() {
    _open = 0;
    _resumeAfter = false;
  }
}
