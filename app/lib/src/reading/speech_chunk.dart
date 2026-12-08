// Speech chunks: the pieces of text given to the speech engine, each
// knowing which block text it covers (ST-13 spec 4.1, plan 3.1).
import 'package:flutter/foundation.dart';
import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart'
    show sentenceEnds;

/// The longest chunk, in UTF-16 code units (spec Q2).
const maxChunkLength = 400;

/// A piece of one block inside a chunk's text.
@immutable
class ChunkPart {
  const ChunkPart({
    required this.block,
    required this.start,
    required this.end,
    required this.page,
    required this.section,
    required this.at,
  });

  /// The block id.
  final String block;

  /// The covered range of the block's text.
  final int start;
  final int end;
  final int page;
  final String? section;

  /// Where this part starts in the chunk's text.
  final int at;

  ChunkPart _moved(int by) => ChunkPart(
    block: block,
    start: start,
    end: end,
    page: page,
    section: section,
    at: at + by,
  );

  @override
  bool operator ==(Object other) =>
      other is ChunkPart &&
      other.block == block &&
      other.start == start &&
      other.end == end &&
      other.at == at;

  @override
  int get hashCode => Object.hash(block, start, end, at);

  @override
  String toString() => 'ChunkPart($block $start-$end @$at)';
}

/// Pages passed over because they had nothing to speak (spec 4.6).
@immutable
class SkippedPages {
  const SkippedPages(this.first, this.last);
  final int first;
  final int last;

  @override
  bool operator ==(Object other) =>
      other is SkippedPages && other.first == first && other.last == last;

  @override
  int get hashCode => Object.hash(first, last);

  @override
  String toString() => 'SkippedPages($first-$last)';
}

/// One request to the speech engine.
@immutable
class SpeechChunk {
  const SpeechChunk({
    required this.text,
    required this.parts,
    required this.sentenceStarts,
    this.skipped,
  });

  final String text;

  /// In text order; usually one, two for a sentence over a page break.
  final List<ChunkPart> parts;

  /// Where each sentence starts in [text]; the first is 0.
  final List<int> sentenceStarts;

  /// Pages with nothing to speak just before this chunk.
  final SkippedPages? skipped;

  SpeechChunk withSkipped(SkippedPages? s) => SpeechChunk(
    text: text,
    parts: parts,
    sentenceStarts: sentenceStarts,
    skipped: s,
  );

  /// The part that holds [offset] in [text] (the last part at or before it).
  ChunkPart partAt(int offset) {
    var found = parts.first;
    for (final p in parts) {
      if (p.at <= offset) found = p;
    }
    return found;
  }

  /// The start of the sentence that holds [offset] in [text].
  int sentenceAt(int offset) {
    var found = 0;
    for (final s in sentenceStarts) {
      if (s <= offset) found = s;
    }
    return found;
  }

  /// This chunk as one chunk for each sentence (ST-19's fade).
  List<SpeechChunk> get sentences => [
    for (final (i, a) in sentenceStarts.indexed)
      _sentence(
        a,
        i + 1 < sentenceStarts.length ? sentenceStarts[i + 1] : text.length,
        i == 0 ? skipped : null,
      ),
  ];

  SpeechChunk _sentence(int a, int b, SkippedPages? skipped) => SpeechChunk(
    text: text.substring(a, b),
    parts: List.unmodifiable(_slice(parts, a, b)),
    sentenceStarts: const [0],
    skipped: skipped,
  );

  @override
  String toString() => 'SpeechChunk(${parts.join(', ')}: "$text")';
}

/// A sentence (or a piece of a long one) on its way into a chunk.
class _Piece {
  _Piece(this.text, this.parts);
  final String text;
  final List<ChunkPart> parts;
  bool get oneBlock => parts.length == 1;
}

// "3." or "iv)" or "1.2." alone: a list or heading number, not a sentence.
final _numberOnly = RegExp(r'^\s*(\d+|[ivxlcIVXLC]+|[a-zA-Z])(\.\d+)*[.)]\s*$');
final _softCut = RegExp(r'[,;:]\s+');
final _space = RegExp(r'\s+');

/// Where sentences start in [text], from [from]: [from] itself, then each
/// sentence end. Headings are one sentence; a lone number is not one.
List<int> sentenceStartsIn(String text, BlockKind kind, {int from = 0}) {
  final starts = [from];
  if (kind == BlockKind.heading) return starts;
  for (final e in sentenceEnds(text)) {
    if (e <= from || e >= text.length) continue;
    if (_numberOnly.hasMatch(text.substring(starts.last, e))) continue;
    starts.add(e);
  }
  return starts;
}

/// The start of the sentence that holds [offset] in [block].
int sentenceStartFor(Block block, int offset) {
  var found = 0;
  for (final s in sentenceStartsIn(block.text, block.kind)) {
    if (s <= offset) found = s;
  }
  return found;
}

/// Splits [text] (one sentence) into ranges of at most [maxChunkLength]:
/// after `, ; :`, else after a space, else hard.
List<(int, int)> _cuts(String text) {
  final out = <(int, int)>[];
  var from = 0;
  while (text.length - from > maxChunkLength) {
    final limit = from + maxChunkLength;
    var cut = -1;
    for (final m in _softCut.allMatches(text, from)) {
      if (m.end > limit) break;
      if (m.end - from >= maxChunkLength ~/ 4) cut = m.end;
    }
    if (cut < 0) {
      for (final m in _space.allMatches(text, from)) {
        if (m.end > limit) break;
        if (m.start > from) cut = m.end;
      }
    }
    if (cut <= from) cut = limit;
    out.add((from, cut));
    from = cut;
  }
  out.add((from, text.length));
  return out;
}

/// The parts of [parts] (over a joined text) that fall in [a, b), with
/// their `at` made relative to [a].
List<ChunkPart> _slice(List<ChunkPart> parts, int a, int b) {
  final out = <ChunkPart>[];
  for (final p in parts) {
    final pEnd = p.at + (p.end - p.start);
    final s = a > p.at ? a : p.at;
    final e = b < pEnd ? b : pEnd;
    if (s >= e) continue;
    out.add(
      ChunkPart(
        block: p.block,
        start: p.start + (s - p.at),
        end: p.start + (e - p.at),
        page: p.page,
        section: p.section,
        at: s - a,
      ),
    );
  }
  return out;
}

/// Turns [blocks] (in reading order) into speech chunks (plan 3.1).
///
/// Only spoken blocks are read. Reading starts at [startBlock] (the first
/// block when null) at the sentence that holds [startOffset], and stops
/// after [endBlock] (the last block when null).
List<SpeechChunk> chunkBlocks(
  List<Block> blocks, {
  String? startBlock,
  int startOffset = 0,
  String? endBlock,
}) {
  final spoken = blocks.where((b) => b.isSpoken).toList();
  var i = 0;
  if (startBlock != null) {
    i = spoken.indexWhere((b) => b.id == startBlock);
    if (i < 0) return const [];
  }
  final pieces = <_Piece>[];
  var offset = startOffset;
  // A sentence that runs over a page break, carried into the next block.
  _Piece? carry;
  for (; i < spoken.length; i++) {
    final b = spoken[i];
    final last = b.id == endBlock || i == spoken.length - 1;
    final from = offset == 0 ? 0 : sentenceStartFor(b, offset);
    offset = 0;
    if (b.text.trim().isEmpty) {
      if (last) break;
      continue;
    }
    final starts = sentenceStartsIn(b.text, b.kind, from: from);
    for (var s = 0; s < starts.length; s++) {
      final a = starts[s];
      final e = s + 1 < starts.length ? starts[s + 1] : b.text.length;
      final part = ChunkPart(
        block: b.id,
        start: a,
        end: e,
        page: b.page,
        section: b.section,
        at: 0,
      );
      var piece = _Piece(b.text.substring(a, e), [part]);
      if (s == 0 && carry != null) {
        // Joined with a space when the break left none.
        final gap = carry.text.endsWith(' ') || piece.text.startsWith(' ')
            ? ''
            : ' ';
        final shift = carry.text.length + gap.length;
        piece = _Piece('${carry.text}$gap${piece.text}', [
          ...carry.parts,
          part._moved(shift),
        ]);
        carry = null;
      }
      final open = s == starts.length - 1 && b.continues && !last;
      if (open) {
        carry = piece;
      } else {
        pieces.add(piece);
      }
    }
    if (last) break;
  }
  if (carry != null) pieces.add(carry);
  return _join(pieces);
}

/// Cuts long pieces, then joins short ones of one block up to the limit.
List<SpeechChunk> _join(List<_Piece> pieces) {
  final cut = <_Piece>[];
  for (final p in pieces) {
    if (p.text.length <= maxChunkLength) {
      cut.add(p);
      continue;
    }
    for (final (a, b) in _cuts(p.text)) {
      cut.add(_Piece(p.text.substring(a, b), _slice(p.parts, a, b)));
    }
  }
  final out = <SpeechChunk>[];
  var text = StringBuffer();
  var parts = <ChunkPart>[];
  var starts = <int>[];
  void flush() {
    if (parts.isEmpty) return;
    out.add(
      SpeechChunk(
        text: text.toString(),
        parts: List.unmodifiable(parts),
        sentenceStarts: List.unmodifiable(starts),
      ),
    );
    text = StringBuffer();
    parts = [];
    starts = [];
  }

  for (final p in cut) {
    final joinable =
        parts.isNotEmpty &&
        parts.length == 1 &&
        p.oneBlock &&
        p.parts.single.block == parts.single.block &&
        p.parts.single.start == parts.single.end &&
        text.length + p.text.length <= maxChunkLength;
    if (!joinable) flush();
    final at = text.length;
    starts.add(at);
    text.write(p.text);
    if (joinable) {
      final q = parts.single;
      parts = [
        ChunkPart(
          block: q.block,
          start: q.start,
          end: p.parts.single.end,
          page: q.page,
          section: q.section,
          at: q.at,
        ),
      ];
    } else {
      parts = [for (final q in p.parts) q._moved(at)];
    }
  }
  flush();
  return out;
}
