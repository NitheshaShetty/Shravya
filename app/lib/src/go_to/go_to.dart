// Go to a section or a page while listening, and Return to where you were
// (ST-16 spec 4.3 to 4.5, plan 3.1 to 3.3).
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../player/player_actions.dart' show textWalkerProvider;
import '../player/text_walker.dart';
import '../preview/preview_controller.dart';
import '../preview/preview_document.dart';
import '../reading/reading_controller.dart';
import '../reading/speech_chunk.dart' show SkippedPages;
import '../start_from/section_facts.dart';

/// Where a Go to goes.
sealed class GoToTarget {
  const GoToTarget();
}

final class SectionGoTo extends GoToTarget {
  const SectionGoTo(this.sectionId);
  final String sectionId;
}

final class PageGoTo extends GoToTarget {
  const PageGoTo(this.page);
  final int page;
}

/// How much listening at the new place keeps the window open (spec Q1).
final returnWindowProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 30),
);

/// The Return window: open while [from] is set.
@immutable
class GoToState {
  const GoToState({
    this.from,
    this.fromScope,
    this.fromResolved,
    this.kept,
    this.keptScope,
  });

  /// Where you were before the first jump.
  final Position? from;

  /// The scope being read then, brought back by Return.
  final Scope? fromScope;
  final ResolvedScope? fromResolved;

  /// Where you were, kept after a Stop or leaving during a window (spec
  /// 4.5.5) until reading starts again. No banner.
  final Position? kept;

  /// The scope being read at [kept] (ST-17 saves it with the place).
  final Scope? keptScope;

  bool get open => from != null;
}

final goToProvider = NotifierProvider<GoToController, GoToState>(
  GoToController.new,
);

class GoToController extends Notifier<GoToState> {
  /// Time spent playing since the last jump.
  final _listened = Stopwatch();
  Timer? _timer;

  @override
  GoToState build() {
    ref.watch(readyImportIdProvider); // A new document closes the window.
    ref.listen(
      readingProvider.select((s) => s.status),
      (_, status) => _statusChanged(status),
    );
    ref.onDispose(() => _timer?.cancel());
    _timer?.cancel();
    _listened
      ..stop()
      ..reset();
    return const GoToState();
  }

  void _statusChanged(ReadingStatus status) {
    if (state.kept != null && status == ReadingStatus.starting) {
      state = const GoToState();
    }
    if (!state.open) return;
    switch (status) {
      case ReadingStatus.idle:
        // Stopped or left: where you were stays the resume position.
        final from = state.from;
        final fromScope = state.fromScope;
        _close();
        state = GoToState(kept: from, keptScope: fromScope);
      case ReadingStatus.finished:
        _close();
      case ReadingStatus.playing:
        _listened.start();
        _schedule();
      case ReadingStatus.starting ||
          ReadingStatus.paused ||
          ReadingStatus.failed:
        _listened.stop();
        _timer?.cancel();
    }
  }

  void _schedule() {
    _timer?.cancel();
    final left = ref.read(returnWindowProvider) - _listened.elapsed;
    _timer = Timer(left.isNegative ? Duration.zero : left, () {
      if (!ref.mounted || !state.open) return;
      if (_listened.elapsed >= ref.read(returnWindowProvider)) {
        _close(); // You kept listening here (spec 4.5.3).
      } else {
        _schedule();
      }
    });
  }

  void _close() {
    _timer?.cancel();
    _listened
      ..stop()
      ..reset();
    if (state.open) state = const GoToState();
  }

  /// Jumps to [target] (spec 4.3) and opens or renews the window (4.4).
  Future<void> go(GoToTarget target) async {
    final doc = ref.read(previewDocumentProvider).value;
    final walker = ref.read(textWalkerProvider);
    if (doc == null || walker == null) return;
    final map = doc.map;
    final reading = ref.read(readingProvider.notifier);
    final now = ref.read(readingProvider);

    // The target: a position to start from, and its first stop.
    final Position position;
    final Stop? stop;
    // Paused at a page: its first spoken text, and the pages passed.
    Position? pausedAt;
    SkippedPages? skipped;
    final Scope newScope;
    switch (target) {
      case SectionGoTo(:final sectionId):
        final section = map.sections
            .where((s) => s.id == sectionId)
            .firstOrNull;
        if (section == null) return;
        stop = await walker.firstStopFrom(section.startBlock);
        if (stop == null) return;
        position = _at(map, stop.block, stop.offset, stop.page, stop.section);
        newScope = StartFromScope(SectionTarget(sectionId));
      case PageGoTo(:final page):
        if (page < 1 || page > doc.pageCount) return;
        // Playing starts on the page's first block, whatever it is:
        // reading passes what is not spoken, and pages with nothing to
        // speak, with its note. Paused moves to the first spoken text.
        final blocks = await PreviewChunkSource(doc).blocksForPage(page);
        final first = blocks.firstOrNull?.id ?? 'p$page-b1';
        stop = await walker.firstStopFrom(first);
        position = _at(map, first, 0, page, sectionAt(map, page)?.id);
        if (stop != null) {
          pausedAt = _at(map, stop.block, stop.offset, stop.page, stop.section);
          if (stop.page > page) skipped = SkippedPages(page, stop.page - 1);
        }
        newScope = StartFromScope(PageTarget(page));
    }
    if (!ref.mounted) return;

    // The sentence being read: nothing to do (spec 5).
    final here = reading.sentencePosition;
    final hasPlace = now.status != ReadingStatus.idle && now.position != null;
    if (hasPlace &&
        here != null &&
        stop != null &&
        stop.block == here.block &&
        stop.offset == here.offset) {
      return;
    }

    // Where you were: kept from the first jump (Q5).
    final scope = now.scope ?? ref.read(previewControllerProvider).scope;
    final resolved =
        reading.resolved ?? ref.read(previewControllerProvider).resolved;
    if (hasPlace && !state.open) {
      state = GoToState(
        from: here ?? now.position,
        fromScope: scope,
        fromResolved: resolved,
      );
    }
    _listened
      ..stop()
      ..reset();
    _timer?.cancel();

    // Outside the scope being read: read from the target to the end (Q2).
    final edges = ScopeEdges.of(scope, resolved);
    if (stop == null || !edges.holds(stop)) {
      final r = await resolveScope(map, PreviewChunkSource(doc), newScope);
      if (!ref.mounted) return;
      reading.useScope(newScope, r);
    }
    if (ref.read(readingProvider).active) {
      await reading.startFrom(position);
    } else {
      await reading.moveTo(pausedAt ?? position, skipped: skipped);
    }
  }

  /// Starts reading at [target] from the Library's "Resume from…" (ST-18
  /// plan 3.6). Playing or paused, it is a jump as above (paused then
  /// plays). Idle with a saved place, the saved place (and its scope) is
  /// "where you were": Return is offered, and the saved place moves only
  /// once the window closes. Finished or never played: reading starts at
  /// the target, with nothing to return to.
  Future<void> startAt(GoToTarget target) async {
    final reading = ref.read(readingProvider.notifier);
    final now = ref.read(readingProvider);
    if (now.active || now.status == ReadingStatus.paused) {
      await go(target);
      if (ref.mounted &&
          ref.read(readingProvider).status == ReadingStatus.paused) {
        await reading.play();
      }
      return;
    }
    final doc = ref.read(previewDocumentProvider).value;
    final walker = ref.read(textWalkerProvider);
    if (doc == null || walker == null) return;
    final map = doc.map;
    final text = PreviewChunkSource(doc);

    final Position position;
    final Scope newScope;
    switch (target) {
      case SectionGoTo(:final sectionId):
        final section = map.sections
            .where((s) => s.id == sectionId)
            .firstOrNull;
        if (section == null) return;
        final stop = await walker.firstStopFrom(section.startBlock);
        if (stop == null) return;
        position = _at(map, stop.block, stop.offset, stop.page, stop.section);
        newScope = StartFromScope(SectionTarget(sectionId));
      case PageGoTo(:final page):
        if (page < 1 || page > doc.pageCount) return;
        final blocks = await text.blocksForPage(page);
        final first = blocks.firstOrNull?.id ?? 'p$page-b1';
        position = _at(map, first, 0, page, sectionAt(map, page)?.id);
        newScope = StartFromScope(PageTarget(page));
    }
    final resolved = await resolveScope(map, text, newScope);
    if (!ref.mounted) return;

    // Where you were: the saved place, with its scope.
    final from = now.status == ReadingStatus.idle ? now.position : null;
    if (from != null) {
      final fromScope = now.scope ?? const WholeScope();
      ResolvedScope? fromResolved;
      try {
        fromResolved = await resolveScope(map, text, fromScope);
      } on Object {
        fromResolved = null; // Return keeps the scope being read.
      }
      if (!ref.mounted) return;
      _close();
      state = GoToState(
        from: from,
        fromScope: fromScope,
        fromResolved: fromResolved,
      );
    }
    reading.useScope(newScope, resolved);
    await reading.startFrom(position);
  }

  /// Goes back to where you were, with its scope (spec 4.4.2).
  Future<void> returnTo() async {
    final s = state;
    final from = s.from;
    if (from == null) return;
    final reading = ref.read(readingProvider.notifier);
    if (s.fromScope != null && s.fromResolved != null) {
      reading.useScope(s.fromScope!, s.fromResolved!);
    }
    if (ref.read(readingProvider).active) {
      await reading.startFrom(from);
    } else {
      await reading.moveTo(from);
    }
    // Closed once reading is back there, so the place saved on closing is
    // where you were (ST-17 plan 3.2).
    if (ref.mounted) _close();
  }

  Position _at(
    Manifest map,
    String block,
    int offset,
    int page,
    String? section,
  ) => Position(
    documentId: map.documentId,
    fingerprint: map.fingerprint,
    block: block,
    offset: offset,
    page: page,
    section: section,
    updatedAt: DateTime.now().toUtc().toIso8601String(),
  );
}

/// Where Shravya will say you are (spec 4.5): where you were while the
/// Return window is open, else the reading position. ST-17 saves it.
final resumePositionProvider = Provider<Position?>(
  (ref) =>
      ref.watch(goToProvider.select((s) => s.from ?? s.kept)) ??
      ref.watch(readingProvider.select((s) => s.position)),
);
