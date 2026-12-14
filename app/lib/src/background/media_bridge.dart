// Joins reading to the phone (ST-15 plan 3.2, 3.3): what the lock screen
// and notification show, what their buttons do, and what happens when a
// call or another app needs the sound. It adds no second way of speaking:
// every press is the same call the player makes.
import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/widgets.dart' show basicLocaleListResolution;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../library/library.dart';
import '../../l10n/app_localizations.dart';
import '../player/player_actions.dart';
import '../player/player_screen.dart' show sectionIndex;
import '../preview/preview_controller.dart';
import '../reading/reading_controller.dart';
import '../voices/sample.dart';
import 'audio_focus.dart';
import 'interruptions.dart';
import 'media_controls.dart';
import 'silence.dart';

/// The strings for the media lines, without a `BuildContext`.
final mediaStringsProvider = Provider<AppLocalizations>(
  (ref) => lookupAppLocalizations(
    basicLocaleListResolution(
      PlatformDispatcher.instance.locales,
      AppLocalizations.supportedLocales,
    ),
  ),
);

final mediaBridgeProvider = Provider<MediaBridge>((ref) {
  final b = MediaBridge(ref);
  ref.onDispose(b._dispose);
  return b;
});

class MediaBridge {
  MediaBridge(this._ref) {
    _controls = _ref.watch(mediaControlsProvider);
    // Without the phone side there is nothing to join (plan 3.5).
    if (!_controls.works) return;
    _focus = _ref.watch(audioFocusProvider);
    _silence = _ref.watch(silenceProvider);
    _subs
      ..add(_controls.commands.listen(_command))
      ..add(_focus.events.listen(_interruption));
    _ref.listen(readingProvider, _readingChanged, fireImmediately: true);
    _ref.listen(previewDocumentProvider, (_, _) => _update());
    // A rename shows on the lock screen at once (ST-18).
    _ref.listen(documentTitleProvider, (_, _) => _update());
  }

  final Ref _ref;
  late final MediaControls _controls;
  late final AudioFocus _focus;
  late final Silence _silence;
  final _subs = <StreamSubscription<Object?>>[];
  final rules = InterruptionRules();

  /// What the controls show now; null when cleared.
  MediaInfo? _shown;

  /// The rules paused or played: that change is not the user's.
  bool _ours = false;

  bool _holding = false;

  void _dispose() {
    if (!_controls.works) return;
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    if (_shown != null) _controls.clear();
    unawaited(_silence.stop());
  }

  ReadingController get _reading => _ref.read(readingProvider.notifier);

  bool _natural() => _reading.readsNatural;

  void _readingChanged(ReadingState? before, ReadingState now) {
    final was = before?.status;
    if (was != now.status) {
      // The silent sound runs while reading plays (plan 3.4a), but not
      // with a natural voice: Shravya plays that sound itself (ST-29).
      unawaited(now.active && !_natural() ? _silence.start() : _silence.stop());
      final ours = _ours;
      _ours = false;
      if (!ours) rules.userActed();
      if (now.status == ReadingStatus.starting) {
        // Asked for on every start: after a lasting loss the phone has
        // taken it back.
        if (!ours) rules.reset();
        _holding = true;
        unawaited(_take());
      } else if ((now.status == ReadingStatus.idle ||
              now.status == ReadingStatus.finished) &&
          _holding) {
        _holding = false;
        unawaited(_focus.release());
      }
    }
    _update();
  }

  Future<void> _take() async {
    final ok = await _focus.take();
    // A call is on: wait, paused, as after any short interruption.
    if (!ok && _ref.read(readingProvider).active) {
      _ours = true;
      await _reading.pause();
    }
  }

  void _update() {
    final s = _ref.read(readingProvider);
    final doc = _ref.read(previewDocumentProvider).value;
    final show = switch (s.status) {
      ReadingStatus.starting ||
      ReadingStatus.playing ||
      ReadingStatus.paused ||
      ReadingStatus.failed => doc != null,
      ReadingStatus.idle || ReadingStatus.finished => false,
    };
    if (!show) {
      if (_shown != null) {
        _shown = null;
        _controls.clear();
      }
      return;
    }
    final l = _ref.read(mediaStringsProvider);
    final map = doc!.map;
    final at =
        s.position ?? _ref.read(previewControllerProvider).resolved?.start;
    var line = '';
    if (at != null) {
      final i = sectionIndex(map.sections, at);
      line = i >= 0
          ? l.mediaLine(map.sections[i].title, at.page, doc.pageCount)
          : l.mediaLinePage(at.page, doc.pageCount);
    }
    final title = _ref.read(documentTitleProvider) ?? map.title;
    final info = MediaInfo(
      title: title,
      line: line,
      playing: s.active,
      waiting: s.status == ReadingStatus.paused && rules.resumeAfter,
    );
    // Word by word the info stays the same: only a new page or section, or
    // play and pause, reach the phone.
    if (info == _shown) return;
    _shown = info;
    _controls.show(info);
  }

  void _command(MediaCommand c) {
    if (_ref.read(previewDocumentProvider).value == null) return;
    rules.userActed();
    // Pause while waiting changes no reading state: the controls still
    // need to stop showing it as waiting.
    _update();
    switch (c) {
      case MediaCommand.play:
        unawaited(_reading.play());
      case MediaCommand.pause:
        unawaited(_reading.pause());
      case MediaCommand.back:
        _ref.read(playerActionsProvider.notifier).tap(Jump.back);
      case MediaCommand.forward:
        _ref.read(playerActionsProvider.notifier).tap(Jump.forward);
      case MediaCommand.stop:
        unawaited(_reading.stop());
    }
  }

  void _interruption(Interruption e) {
    // A voice sample is short: any interruption just stops it (spec 4.5.5).
    if (e is! InterruptionEnded) {
      unawaited(_ref.read(sampleProvider.notifier).stop());
    }
    final s = _ref.read(readingProvider);
    final action = rules.on(
      e,
      playing: s.active,
      paused: s.status == ReadingStatus.paused,
    );
    switch (action) {
      case InterruptionAction.none:
        // An end without going on: no longer waiting.
        _update();
      case InterruptionAction.pause:
        _ours = true;
        unawaited(_reading.pause());
      case InterruptionAction.play:
        _ours = true;
        unawaited(_reading.play());
    }
  }
}
