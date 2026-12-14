// How a natural voice splits a chunk (ST-29 plan 3.4). Speech is made and
// played one piece at a time, so the first words come quickly and the
// place is known at each piece.

/// A piece of a chunk's text: [start] to [end].
class Piece {
  const Piece(this.start, this.end);
  final int start;
  final int end;

  String of(String text) => text.substring(start, end);

  @override
  bool operator ==(Object other) =>
      other is Piece && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'Piece($start, $end)';
}

/// Longest piece; longer sentences are cut at a comma or a space.
const pieceLength = 160;

/// The first piece of a reading is short, so the first words come soon.
const firstPieceLength = 24;

/// After the first piece, each limit is this much larger than the one
/// before, up to [pieceLength]. A slow phone makes the next piece while
/// the one before plays, so pieces must not grow faster than it makes
/// speech (the Nord makes Hindi about 1.5 times faster than it plays).
const pieceGrowth = 1.3;

/// The limit for the piece after one limited to [limit]. It grows with
/// the limit, not the piece: pieces made on 2026-12-14 that grew only
/// after long pieces stayed short, and short pieces are made more slowly
/// (the Nord made them only 1.1 times faster than they play).
int nextLimit(int limit, {int max = pieceLength}) =>
    (limit * pieceGrowth).ceil().clamp(1, max);

final _sentenceEnd = RegExp(r'[.?!।॥]+["”’)]*\s+');
final _soft = RegExp(r'[,;:—]\s+|\s+');

/// [text] in pieces: sentences, cut to at most [max] letters (the first
/// to [first], each after it to [nextLimit] of the one before). Pieces cover the text without gaps; spaces between them
/// belong to the piece before.
List<Piece> piecesOf(String text, {int max = pieceLength, int? first}) {
  final out = <Piece>[];
  var at = 0;
  var grown = first;
  final ends = [for (final m in _sentenceEnd.allMatches(text)) m.end];
  if (ends.isEmpty || ends.last != text.length) ends.add(text.length);
  for (final end in ends) {
    while (at < end) {
      final limit = grown ?? max;
      if (grown != null) grown = nextLimit(grown, max: max);
      if (end - at <= limit) {
        out.add(Piece(at, end));
        at = end;
        break;
      }
      // The last comma or space within the limit; else cut at the limit.
      var cut = -1;
      for (final m in _soft.allMatches(text.substring(at, at + limit))) {
        if (m.start > 0) cut = at + m.end;
      }
      if (cut <= at) cut = at + limit;
      out.add(Piece(at, cut));
      at = cut;
    }
  }
  return [
    for (final p in out)
      if (p.of(text).trim().isNotEmpty) p,
  ];
}

/// The start of the word at or before [offset] in [text].
int wordStart(String text, int offset) {
  var i = offset.clamp(0, text.length);
  while (i > 0 && !_isSpace(text.codeUnitAt(i - 1))) {
    i--;
  }
  return i;
}

bool _isSpace(int c) => c == 0x20 || c == 0x0A || c == 0x09 || c == 0x0D;
