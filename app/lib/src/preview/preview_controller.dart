// The preview's state (ST-10 plan 3.5, ST-11 plan 3.6): the document,
// show-skipped and the chosen scope. ST-09's ImportController still owns the
// import folder.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../import/import_controller.dart';
import '../import/import_state.dart';
import '../start_from/scope_file.dart';
import '../resume/kept_document.dart';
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
  const PreviewSettings({
    this.showSkipped = true,
    this.scope = const WholeScope(),
    this.resolved,
    this.jumps = 0,
    this.choices = 0,
  });

  /// Show excluded blocks, muted and labelled (spec 4.4, Q3: on by default).
  final bool showSkipped;

  /// What to play (ST-11): the whole document until the user chooses.
  final Scope scope;

  /// Where [scope] starts and stops; null for the whole document.
  final ResolvedScope? resolved;

  /// Counts the times the text should jump to the start (a choice from the
  /// "Start from" card; a tapped paragraph is already on screen).
  final int jumps;

  /// Counts the user's choices (a scope, a paragraph, "from the
  /// beginning"): a new one replaces the saved place (ST-17 spec 4.3.5).
  final int choices;

  /// The chosen start, or null for the beginning.
  Position? get start => resolved?.start;

  PreviewSettings withSkipped(bool on) => PreviewSettings(
    showSkipped: on,
    scope: scope,
    resolved: resolved,
    jumps: jumps,
    choices: choices,
  );
}

final previewControllerProvider =
    NotifierProvider<PreviewController, PreviewSettings>(PreviewController.new);

class PreviewController extends Notifier<PreviewSettings> {
  @override
  PreviewSettings build() {
    // A new import starts with the defaults.
    final id = ref.watch(readyImportIdProvider);
    // The document kept from the last run comes back with its "Start from"
    // choice (ST-17 plan 3.1), once its text is open.
    final kept = ref.read(keptDocumentProvider);
    if (id != null && kept?.id == id && kept!.scope is! WholeScope) {
      unawaited(_restore(id, kept.scope));
    }
    return const PreviewSettings();
  }

  Future<void> _restore(String id, Scope scope) async {
    try {
      final doc = await ref.read(previewDocumentProvider.future);
      if (doc == null || !ref.mounted) return;
      final resolved = await resolveScope(
        doc.map,
        PreviewChunkSource(doc),
        scope,
      );
      if (!ref.mounted || ref.read(readyImportIdProvider) != id) return;
      // Only if nothing was chosen meanwhile.
      if (state.resolved != null) return;
      state = PreviewSettings(
        showSkipped: state.showSkipped,
        scope: scope,
        resolved: resolved,
        jumps: state.jumps,
        choices: state.choices,
      );
    } on Object {
      // The choice no longer fits the document: the whole document.
    }
  }

  void showSkipped(bool on) => state = state.withSkipped(on);

  /// "Start listening from here" on [block] (ST-10 spec 4.5).
  Future<void> chooseStart(Manifest map, Block block) async {
    if (!canStartAt(block)) return;
    await choose(scopeAt(block), resolvedAt(map, block));
  }

  /// Keeps [scope], already [resolved]: on screen now, then in `scope.json`
  /// (ST-11 spec 4.4). It replaces any earlier choice. With [jump], the
  /// text moves to the start.
  Future<void> choose(
    Scope scope,
    ResolvedScope resolved, {
    bool jump = false,
  }) async {
    state = PreviewSettings(
      showSkipped: state.showSkipped,
      scope: scope,
      resolved: resolved,
      jumps: state.jumps + (jump ? 1 : 0),
      choices: state.choices + 1,
    );
    await _keep(scope);
  }

  /// "Start from the beginning": the whole document again.
  Future<void> reset() async {
    state = PreviewSettings(
      showSkipped: state.showSkipped,
      jumps: state.jumps,
      choices: state.choices + 1,
    );
    await _keep(const WholeScope());
  }

  Future<void> _keep(Scope scope) async {
    final id = ref.read(readyImportIdProvider);
    if (id == null) return;
    try {
      await ref.read(importStoreProvider).folder(id).writeScope(scope);
    } on Object {
      // Kept for this session only; the next choice tries again.
    }
  }
}
