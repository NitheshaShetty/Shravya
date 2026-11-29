import 'package:meta/meta.dart';

import '../models/manifest.dart';
import '../models/position.dart';
import '../models/scope.dart';
import '../models/text_chunk.dart';
import '../validation/contract_error.dart';
import '../validation/semantic.dart';
import 'chunk_source.dart';

/// Thrown when a scope can't be resolved (spec 6.2, invalid input).
class ScopeError implements Exception {
  const ScopeError(this.code, this.message, {required this.pageCount});

  /// An [ErrorCodes] scope code, or [nothingToPlay].
  final String code;

  /// Human-readable, includes the valid range for page errors.
  final String message;

  /// Valid pages are 1 to [pageCount].
  final int pageCount;

  /// The scope is valid but contains no spoken text (for example a section
  /// made only of excluded references).
  static const nothingToPlay = 'scope.nothingToPlay';

  @override
  String toString() => 'ScopeError($code): $message';
}

/// Where playback starts and stops for a scope.
@immutable
class ResolvedScope {
  const ResolvedScope({
    required this.start,
    required this.endBlock,
    required this.skippedPages,
    required this.containingSection,
    this.restored,
  });

  /// Always at offset 0 of a spoken block, unless restored from a saved
  /// position (then the saved offset is kept).
  final Position start;

  /// Last block to play, inclusive. Null means play to the end.
  final String? endBlock;

  /// Pages skipped from the target because they had no spoken text. The UI
  /// should tell the user (PRD 8.7.1 edge case).
  final List<int> skippedPages;

  /// The section the start falls in, for display.
  final String? containingSection;

  /// Set when a [WholeScope] resumed from a saved position.
  final RestoredPosition? restored;
}

/// Result of restoring a saved position (spec 6.3).
@immutable
class RestoredPosition {
  const RestoredPosition(this.position, {required this.step});

  final Position position;

  /// Which rule in spec 6.3 was used: 1 same block, 2 same page,
  /// 3 same section, 4 document start.
  final int step;

  /// True when the position is not where it was saved; tell the user.
  bool get moved => step != 1;
}

/// Resolves [scope] against a document (spec 6.1, 6.2).
///
/// For a [WholeScope], a [saved] position is restored with
/// [restorePosition] and used as the start.
Future<ResolvedScope> resolveScope(
  Manifest m,
  ChunkSource text,
  Scope scope, {
  Position? saved,
  DateTime Function()? clock,
}) async {
  final r = _Resolver(m, text, clock ?? () => DateTime.now().toUtc());
  final invalid = validateScope(m, scope);
  if (invalid.isNotEmpty) {
    throw ScopeError(
      invalid.first.code,
      invalid.first.message,
      pageCount: m.pageCount,
    );
  }

  switch (scope) {
    case WholeScope():
      if (saved != null) {
        final restored = await restorePosition(m, text, saved, clock: clock);
        return ResolvedScope(
          start: restored.position,
          endBlock: null,
          skippedPages: const [],
          containingSection: restored.position.section,
          restored: restored,
        );
      }
      return r.result(await r.firstSpokenFrom(1, 0), null);

    case StartFromScope(target: PageTarget(:final page)):
      return r.result(
        await r.firstSpokenFrom(page, 0, recordSkips: true),
        null,
      );

    case StartFromScope(target: SectionTarget(:final section)):
      return r.result(await r.fromBlock(m.section(section)!.startBlock), null);

    case StartFromScope(target: BlockTarget(:final block)):
      return r.result(await r.fromBlock(block), null);

    case SectionOnlyScope(:final section):
      final s = m.section(section)!;
      final start = await r.fromBlock(s.startBlock);
      final endExclusive = r.sectionEndExclusive(s);
      final end = endExclusive == null
          ? await r.lastSpokenUpToPage(m.pageCount)
          : await r.lastSpokenBefore(endExclusive);
      if (start == null ||
          end == null ||
          (endExclusive != null && !_before(start.id, endExclusive))) {
        throw ScopeError(
          ScopeError.nothingToPlay,
          'Section "${s.title}" has no text to read aloud.',
          pageCount: m.pageCount,
        );
      }
      return r.result(start, end.id);

    case PageRangeScope(:final startPage, :final endPage):
      final start = await r.firstSpokenFrom(startPage, 0, recordSkips: true);
      final end = await r.lastSpokenUpToPage(endPage);
      if (start == null || end == null || start.page > endPage) {
        throw ScopeError(
          ScopeError.nothingToPlay,
          'Pages $startPage to $endPage have no text to read aloud.',
          pageCount: m.pageCount,
        );
      }
      return r.result(start, end.id);
  }
}

/// Restores a saved position against the current map (spec 6.3).
///
/// When the fingerprint matches, the position is used as it is (step 1).
/// When it differs, step 1 also needs [previous]: the map the position was
/// saved against, to confirm the block's text is unchanged up to the offset.
/// Without it, restore starts at step 2.
Future<RestoredPosition> restorePosition(
  Manifest m,
  ChunkSource text,
  Position saved, {
  ChunkSource? previous,
  DateTime Function()? clock,
}) async {
  final r = _Resolver(m, text, clock ?? () => DateTime.now().toUtc());

  // Step 1: same block, text unchanged up to the offset.
  final current = await text.block(saved.block);
  if (current != null && saved.offset <= current.text.length) {
    var unchanged = saved.fingerprint == m.fingerprint;
    if (!unchanged && previous != null) {
      final old = await previous.block(saved.block);
      unchanged =
          old != null &&
          saved.offset <= old.text.length &&
          old.text.substring(0, saved.offset) ==
              current.text.substring(0, saved.offset);
    }
    if (unchanged) {
      return RestoredPosition(
        r.position(current, offset: saved.offset),
        step: 1,
      );
    }
  }

  // Step 2: same page number.
  if (saved.page >= 1 && saved.page <= m.pageCount) {
    final b = await r.firstSpokenFrom(saved.page, 0);
    if (b != null) return RestoredPosition(r.position(b), step: 2);
  }

  // Step 3: same section.
  final section = saved.section == null ? null : m.section(saved.section!);
  if (section != null) {
    final b = await r.fromBlock(section.startBlock);
    if (b != null) return RestoredPosition(r.position(b), step: 3);
  }

  // Step 4: start of the document.
  final b = await r.firstSpokenFrom(1, 0);
  if (b == null) {
    throw ScopeError(
      ScopeError.nothingToPlay,
      'This document has no text to read aloud.',
      pageCount: m.pageCount,
    );
  }
  return RestoredPosition(r.position(b), step: 4);
}

/// True when block [a] comes before block [b] in reading order.
bool _before(String a, String b) {
  final pa = pageOfBlockId(a)!, pb = pageOfBlockId(b)!;
  return pa < pb || (pa == pb && indexOfBlockId(a)! < indexOfBlockId(b)!);
}

class _Resolver {
  _Resolver(this.m, this.text, this.clock);

  final Manifest m;
  final ChunkSource text;
  final DateTime Function() clock;
  final List<int> skipped = [];

  Position position(Block b, {int offset = 0}) => Position(
    documentId: m.documentId,
    fingerprint: m.fingerprint,
    block: b.id,
    offset: offset,
    page: b.page,
    section: b.section,
    updatedAt: clock().toIso8601String().replaceFirst(RegExp(r'\.\d+'), ''),
  );

  ResolvedScope result(Block? start, String? endBlock) {
    if (start == null) {
      throw ScopeError(
        ScopeError.nothingToPlay,
        'There is no text to read aloud from here to the end.',
        pageCount: m.pageCount,
      );
    }
    return ResolvedScope(
      start: position(start),
      endBlock: endBlock,
      skippedPages: List.unmodifiable(skipped),
      containingSection: start.section,
    );
  }

  /// First spoken block at or after index [fromIndex] (0-based) on [page],
  /// moving forward through later pages.
  Future<Block?> firstSpokenFrom(
    int page,
    int fromIndex, {
    bool recordSkips = false,
  }) async {
    for (var p = page; p <= m.pageCount; p++) {
      final blocks = await text.blocksForPage(p);
      for (var i = p == page ? fromIndex : 0; i < blocks.length; i++) {
        if (blocks[i].isSpoken) return blocks[i];
      }
      if (recordSkips) skipped.add(p);
    }
    return null;
  }

  /// The block [id] if spoken, else the next spoken block after it.
  Future<Block?> fromBlock(String id) async {
    final page = pageOfBlockId(id)!;
    final blocks = await text.blocksForPage(page);
    final i = blocks.indexWhere((b) => b.id == id);
    return firstSpokenFrom(page, i < 0 ? 0 : i);
  }

  /// Last spoken block on or before [page].
  Future<Block?> lastSpokenUpToPage(int page) async {
    for (var p = page; p >= 1; p--) {
      final blocks = await text.blocksForPage(p);
      for (var i = blocks.length - 1; i >= 0; i--) {
        if (blocks[i].isSpoken) return blocks[i];
      }
    }
    return null;
  }

  /// Last spoken block strictly before block [id].
  Future<Block?> lastSpokenBefore(String id) async {
    final page = pageOfBlockId(id)!;
    final blocks = await text.blocksForPage(page);
    final i = blocks.indexWhere((b) => b.id == id);
    for (var j = (i < 0 ? blocks.length : i) - 1; j >= 0; j--) {
      if (blocks[j].isSpoken) return blocks[j];
    }
    return page > 1 ? lastSpokenUpToPage(page - 1) : null;
  }

  /// Start block of the next section at the same or a higher level, or null
  /// when [s] runs to the end of the document (spec 4.4).
  String? sectionEndExclusive(Section s) {
    final i = m.sections.indexOf(s);
    for (var j = i + 1; j < m.sections.length; j++) {
      if (m.sections[j].level <= s.level) return m.sections[j].startBlock;
    }
    return null;
  }
}
