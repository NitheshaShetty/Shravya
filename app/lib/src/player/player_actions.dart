// The player's jumps: back and forward 15 seconds, previous and next
// section (ST-14 spec 4.7, 4.8; plan 3.4, 3.5).
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../preview/preview_controller.dart';
import '../preview/preview_document.dart';
import '../reading/reading_controller.dart';
import '../reading/speed.dart';
import 'jumps.dart';
import 'text_walker.dart';

enum Jump { back, forward, previousSection, nextSection }

/// The walker over the open document's text.
final textWalkerProvider = Provider<TextWalker?>((ref) {
  final doc = ref.watch(previewDocumentProvider).value;
  return doc == null
      ? null
      : TextWalker(PreviewChunkSource(doc), doc.pageCount);
});

/// Which section buttons are on (spec 4.8). Back and Forward are on
/// whenever there is a place.
@immutable
class PlayerButtons {
  const PlayerButtons({this.previousSection = false, this.nextSection = false});
  final bool previousSection;
  final bool nextSection;
}

final playerButtonsProvider = FutureProvider<PlayerButtons>((ref) async {
  final at = ref.watch(readingProvider.select((s) => s.position));
  final walker = ref.watch(textWalkerProvider);
  final sections =
      ref.watch(previewDocumentProvider).value?.map.sections ?? const [];
  if (at == null || walker == null || sections.isEmpty) {
    return const PlayerButtons();
  }
  final edges = _edges(ref);
  final restart = charsFor(restartSeconds, ref.read(speedProvider));
  Future<bool> on(bool next) async =>
      await sectionTarget(
        walker,
        sections,
        block: at.block,
        offset: at.offset,
        next: next,
        restartChars: restart,
        edges: edges,
      ) !=
      null;
  return PlayerButtons(
    previousSection: await on(false),
    nextSection: await on(true),
  );
});

/// How far jumps may go: the scope being read, or else the kept one.
ScopeEdges _edges(Ref ref) {
  final reading = ref.read(readingProvider.notifier);
  final resolved = reading.resolved;
  if (resolved != null) {
    return ScopeEdges.of(ref.read(readingProvider).scope, resolved);
  }
  final kept = ref.read(previewControllerProvider);
  return ScopeEdges.of(kept.scope, kept.resolved);
}

final playerActionsProvider = NotifierProvider<PlayerActions, Jump?>(
  PlayerActions.new,
);

/// Gathers taps: taps of one button within the pause add up to one jump
/// (spec 4.7). The state is the jump waiting to happen.
class PlayerActions extends Notifier<Jump?> {
  Timer? _timer;
  int _taps = 0;

  @override
  Jump? build() {
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  void tap(Jump jump) {
    if (state != jump) _taps = 0;
    _timer?.cancel();
    _taps++;
    state = jump;
    _timer = Timer(ref.read(speedPauseProvider), () => unawaited(_go()));
  }

  Future<void> _go() async {
    final jump = state;
    final taps = _taps;
    _taps = 0;
    if (jump == null) return;
    try {
      await _jump(jump, taps);
    } finally {
      if (ref.mounted && state == jump && _taps == 0) state = null;
    }
  }

  Future<void> _jump(Jump jump, int taps) async {
    final at = ref.read(readingProvider).position;
    final walker = ref.read(textWalkerProvider);
    final doc = ref.read(previewDocumentProvider).value;
    if (at == null || walker == null || doc == null) return;
    final edges = _edges(ref);
    final speed = ref.read(speedProvider);
    final reading = ref.read(readingProvider.notifier);
    Stop? target;
    switch (jump) {
      case Jump.back || Jump.forward:
        target = await skipTarget(
          walker,
          block: at.block,
          offset: at.offset,
          chars: charsFor(skipSeconds * taps, speed),
          back: jump == Jump.back,
          edges: edges,
        );
        if (target == null && jump == Jump.forward) {
          if (ref.mounted) await reading.finishNow();
          return;
        }
      case Jump.previousSection || Jump.nextSection:
        var block = at.block, offset = at.offset;
        for (var i = 0; i < taps; i++) {
          final t = await sectionTarget(
            walker,
            doc.map.sections,
            block: block,
            offset: offset,
            next: jump == Jump.nextSection,
            restartChars: charsFor(restartSeconds, speed),
            edges: edges,
          );
          if (t == null) break;
          target = t;
          block = t.block;
          offset = t.offset;
        }
    }
    if (target == null || !ref.mounted) return;
    // Reading moved on while the target was worked out: still jump.
    final position = Position(
      documentId: doc.map.documentId,
      fingerprint: doc.map.fingerprint,
      block: target.block,
      offset: target.offset,
      page: target.page,
      section: target.section,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
    if (ref.read(readingProvider).active) {
      await reading.startFrom(position);
    } else {
      await reading.moveTo(position);
    }
  }
}
