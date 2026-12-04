// The preview's state (ST-10 plan 3.5): the document, show-skipped and the
// start point. ST-09's ImportController still owns the import folder.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../import/import_controller.dart';
import '../import/import_state.dart';
import 'preview_document.dart';
import 'start_point.dart';

/// The ready import's folder id, or null when there is no ready import.
final readyImportIdProvider = Provider<String?>(
  (ref) => ref.watch(
    importControllerProvider.select((s) => s is ImportReady ? s.info.id : null),
  ),
);

/// The ready import's text. Tests override this with a document in memory.
final previewDocumentProvider = FutureProvider<PreviewDocument?>((ref) async {
  final id = ref.watch(readyImportIdProvider);
  if (id == null) return null;
  final doc = await PreviewDocument.open(
    ref.read(importStoreProvider).folder(id),
  );
  ref.onDispose(doc.dispose);
  return doc;
});

class PreviewSettings {
  const PreviewSettings({this.showSkipped = true, this.start});

  /// Show excluded blocks, muted and labelled (spec 4.4, Q3: on by default).
  final bool showSkipped;

  /// The chosen start, or null for the beginning (spec 4.5).
  final Position? start;
}

final previewControllerProvider =
    NotifierProvider<PreviewController, PreviewSettings>(PreviewController.new);

class PreviewController extends Notifier<PreviewSettings> {
  @override
  PreviewSettings build() {
    // A new import starts with the defaults.
    ref.watch(readyImportIdProvider);
    return const PreviewSettings();
  }

  void showSkipped(bool on) =>
      state = PreviewSettings(showSkipped: on, start: state.start);

  /// Keeps [block] as the start: in memory now, and in `start.json`.
  Future<void> chooseStart(Manifest map, Block block) async {
    if (!canStartAt(block)) return;
    final start = positionAt(map, block);
    state = PreviewSettings(showSkipped: state.showSkipped, start: start);
    final id = ref.read(readyImportIdProvider);
    if (id == null) return;
    try {
      await ref.read(importStoreProvider).folder(id).writeStart(start);
    } on Object {
      // Kept for this session only; the next choice tries again.
    }
  }
}
