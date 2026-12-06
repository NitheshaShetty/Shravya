// Saves the place while listening (ST-17 spec 4.2, plan 3.2): ST-16's
// resume position at the start of the sentence, with the scope being read,
// in `place.json`.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show AppLifecycleListener;

import '../go_to/go_to.dart';
import '../import/import_controller.dart';
import '../library/library.dart';
import '../preview/preview_controller.dart';
import '../reading/reading_controller.dart';
import 'kept_document.dart';

/// Where the place is written. Tests use one in memory.
abstract interface class PlaceStore {
  Future<void> write(String id, SavedPlace place);
  Future<void> clear(String id);
}

class FolderPlaceStore implements PlaceStore {
  const FolderPlaceStore(this.ref);
  final Ref ref;

  @override
  Future<void> write(String id, SavedPlace place) =>
      ref.read(importStoreProvider).folder(id).writePlace(place);

  @override
  Future<void> clear(String id) =>
      ref.read(importStoreProvider).folder(id).clearPlace();
}

final placeStoreProvider = Provider<PlaceStore>(FolderPlaceStore.new);

/// At most one write in this time while playing (spec Q2).
const placeSaveGap = Duration(seconds: 2);

/// The clock and the timer, so tests can drive them.
final placeClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
final placeTimerProvider = Provider<Timer Function(Duration, void Function())>(
  (ref) => Timer.new,
);

/// Calls back when the app is hidden or closing (spec 4.2.2). Returns a
/// function that stops listening.
final appHidingProvider = Provider<void Function() Function(void Function())>(
  (ref) => (onHide) {
    final l = AppLifecycleListener(onHide: onHide, onDetach: onHide);
    return l.dispose;
  },
);

/// On while a document is ready; `ShravyaApp` keeps it.
final placeSaverProvider = Provider<PlaceSaver?>((ref) {
  final id = ref.watch(readyImportIdProvider);
  if (id == null) return null;
  final saver = PlaceSaver(ref, id);
  ref.onDispose(saver._dispose);
  return saver;
});

class PlaceSaver {
  PlaceSaver(this.ref, this.id) {
    ref.listen(readingProvider, (prev, next) {
      if (prev?.status != next.status) {
        switch (next.status) {
          case ReadingStatus.paused ||
              ReadingStatus.idle ||
              ReadingStatus.finished ||
              ReadingStatus.failed:
            saveNow();
          case ReadingStatus.playing:
            _whilePlaying();
          case ReadingStatus.starting:
            // "Recently played" (ST-18 plan 3.4).
            unawaited(ref.read(libraryProvider.notifier).touch(id));
        }
      } else if (next.status == ReadingStatus.playing) {
        _whilePlaying();
      }
    });
    // ST-16's window closing, by time or by Return (spec 4.2.2).
    ref.listen(goToProvider.select((s) => s.open), (was, open) {
      if (was == true && !open) saveNow();
    });
    // A new "Start from" choice replaces the saved place (spec 4.3.5).
    ref.listen(previewControllerProvider.select((p) => p.choices), (_, _) {
      // As reading does: not while playing or paused.
      final r = ref.read(readingProvider);
      if (!r.active && r.status != ReadingStatus.paused) _clear();
    });
    _stopHiding = ref.read(appHidingProvider)(saveNow);
  }

  final Ref ref;
  final String id;
  late final void Function() _stopHiding;

  SavedPlace? _written;
  SavedPlace? _waiting;
  DateTime? _lastWrite;
  Timer? _timer;
  Future<void>? _writing;
  bool _disposed = false;

  DateTime _now() => ref.read(placeClockProvider)();

  /// What to save now (plan 3.2), or null with no place.
  SavedPlace? current() {
    final go = ref.read(goToProvider);
    final reading = ref.read(readingProvider);
    final scope = reading.scope ?? ref.read(previewControllerProvider).scope;
    if (go.from case final from?) {
      return SavedPlace(from, go.fromScope ?? scope);
    }
    if (go.kept case final kept?) {
      return SavedPlace(kept, go.keptScope ?? scope);
    }
    if (reading.status == ReadingStatus.finished) {
      final at = reading.position;
      return at == null ? null : SavedPlace(at, scope, finished: true);
    }
    final at = ref.read(readingProvider.notifier).sentencePosition;
    return at == null ? null : SavedPlace(at, scope);
  }

  /// While playing: when the sentence changed, at most once per gap.
  void _whilePlaying() {
    final place = current();
    if (place == null || place == _written || place == _waiting) return;
    _waiting = place;
    final last = _lastWrite;
    final wait = last == null
        ? Duration.zero
        : placeSaveGap - _now().difference(last);
    if (wait <= Duration.zero) {
      _flush();
    } else {
      _timer ??= ref.read(placeTimerProvider)(wait, () {
        _timer = null;
        _flush();
      });
    }
  }

  /// Pause, Stop, the end, a failure, the window closing, the app hiding.
  void saveNow() {
    if (_disposed) return;
    final place = current();
    if (place == null) return;
    _waiting = place;
    _timer?.cancel();
    _timer = null;
    _flush();
  }

  /// Writes the waiting place, one write at a time (a newer place replaces
  /// one still waiting).
  void _flush() {
    if (_writing != null || _disposed) return;
    final place = _waiting;
    _waiting = null;
    if (place == null || place == _written) return;
    _lastWrite = _now();
    // Taken now: opening another document disposes this saver while its
    // last write (the one Stop made) is still going.
    final store = ref.read(placeStoreProvider);
    final library = ref.read(libraryProvider.notifier);
    _writing = () async {
      try {
        await store.write(id, place);
        _written = place;
        // The Library's line follows (ST-18 plan 3.4).
        library.placeSaved(id, place);
      } on Object {
        // Tried again at the next trigger (spec 4.2.5).
      } finally {
        _writing = null;
      }
      if (_waiting != null) _flush();
    }();
  }

  Future<void> _clear() async {
    _timer?.cancel();
    _timer = null;
    _waiting = null;
    final store = ref.read(placeStoreProvider);
    final library = ref.read(libraryProvider.notifier);
    await idle();
    try {
      await store.clear(id);
      _written = null;
      library.placeSaved(id, null);
    } on Object {
      // Left as it is: the next save replaces it.
    }
  }

  /// Waits for the write in progress (tests).
  Future<void> idle() async {
    while (_writing != null) {
      await _writing;
    }
  }

  void _dispose() {
    _disposed = true;
    _timer?.cancel();
    _stopHiding();
  }
}
