// The voice packs on the phone, for the screens (ST-29 spec 4.2): which
// natural voices are offered, which packs are downloading, and removing.
import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../reading/reading_controller.dart';
import '../reading/speed.dart';
import '../voices/voice_state.dart';
import 'catalog.dart';
import 'downloader.dart';
import 'natural_engine.dart';
import 'pack_store.dart';

/// Set at start-up; tests use a folder of their own.
final packStoreProvider = Provider<PackStore>(
  (ref) => PackStore(Directory('${Directory.systemTemp.path}/no-voices')),
);

/// The natural engine, for how fast a voice is made (the speed note);
/// set at start-up, null in tests of the phone's voices.
final naturalEngineProvider = Provider<NaturalEngine?>((ref) => null);

/// Loads the open document's natural voice when the document opens, not
/// on Play: the first words then come within 2 s (spec 3.4). Watched by
/// the app shell.
///
/// While not reading (before Play, paused, stopped), it also makes the first
/// pieces of what Play will read, so speech starts with some already made
/// and the next pieces keep up (ST-29 D2).
final warmNaturalProvider = Provider<void>((ref) {
  final engine = ref.watch(naturalEngineProvider);
  if (engine == null) return;
  // While another document's voice loads, the old one is still the value.
  final chosen = ref.watch(documentVoiceProvider);
  if (chosen.isLoading) return;
  final v = chosen.value?.voice;
  if (v == null || !v.natural || !v.installed) return;
  if (ref.read(stoppedNaturalProvider).contains(v.id)) return;
  // Runs again when reading stops or pauses, or its place moves.
  final idle = ref.watch(
    readingProvider.select(
      (s) => s.active
          ? null
          : (s.status, s.position?.block, s.position?.offset, s.scope),
    ),
  );
  final voice = v.raw.natural!;
  final reading = ref.read(readingProvider.notifier);
  final rate = engineRate(ref.watch(speedProvider));
  unawaited(() async {
    await engine.warm(voice);
    if (idle == null) return;
    final text = await reading.firstText();
    if (text == null || text.trim().isEmpty) return;
    await engine.premake(voice, rate, text);
  }());
});

/// The natural voices the app offers: the catalog's, set at start-up.
/// Empty by default, so tests of the phone's voices see only those.
final naturalOfferProvider = Provider<List<NaturalVoice>>((ref) => const []);

final packDownloaderProvider = Provider<PackDownloader>(
  (ref) => PackDownloader(ref.watch(packStoreProvider)),
);

/// One pack's download, as the screens show it.
class PackDownload {
  const PackDownload({
    this.done = 0,
    this.total = 0,
    this.running = false,
    this.problem,
    this.need,
  });

  final int done;
  final int total;
  final bool running;

  /// Why the last try stopped; null while running or after success.
  final DownloadProblem? problem;

  /// For [DownloadProblem.space]: the bytes needed.
  final int? need;

  double get fraction => total == 0 ? 0 : done / total;
}

final packDownloadsProvider =
    NotifierProvider<PackDownloads, Map<String, PackDownload>>(
      PackDownloads.new,
    );

/// Downloads packs one at a time each, and lists the new voices when one
/// is in place.
class PackDownloads extends Notifier<Map<String, PackDownload>> {
  final _cancels = <String, DownloadCancel>{};

  @override
  Map<String, PackDownload> build() => const {};

  PackDownload? of(Pack pack) => state[pack.id];

  void _set(Pack pack, PackDownload d) {
    if (ref.mounted) state = {...state, pack.id: d};
  }

  Future<void> start(Pack pack) async {
    if (state[pack.id]?.running ?? false) return;
    final cancel = _cancels[pack.id] = DownloadCancel();
    final downloader = ref.read(packDownloaderProvider);
    _set(pack, PackDownload(total: pack.size, running: true));
    var last = 0;
    try {
      await downloader.download(
        pack,
        cancel: cancel,
        progress: (done, total) {
          // A step of 1% at most, so the screen isn't rebuilt too often.
          if (done - last < total ~/ 100 && done < total) return;
          last = done;
          _set(pack, PackDownload(done: done, total: total, running: true));
        },
      );
      if (!ref.mounted) return;
      state = {...state}..remove(pack.id);
      await ref.read(voicesProvider.notifier).reload();
    } on DownloadFailed catch (e) {
      if (e.problem == DownloadProblem.cancelled) {
        if (ref.mounted) state = {...state}..remove(pack.id);
        return;
      }
      _set(
        pack,
        PackDownload(
          done: pack.size - downloader.remaining(pack),
          total: pack.size,
          problem: e.problem,
          need: e.problem == DownloadProblem.space
              ? int.tryParse(e.detail ?? '')
              : null,
        ),
      );
    } finally {
      if (identical(_cancels[pack.id], cancel)) _cancels.remove(pack.id);
    }
  }

  void cancel(Pack pack) => _cancels[pack.id]?.cancel();

  /// Removes a pack's files (Settings).
  Future<void> remove(Pack pack) async {
    cancel(pack);
    await ref.read(packStoreProvider).remove(pack);
    if (ref.mounted) state = {...state}..remove(pack.id);
    await ref.read(voicesProvider.notifier).reload();
  }
}

/// A size in whole megabytes, as the screens show it ("80").
int megabytes(int bytes) => (bytes / 1000000).round();
