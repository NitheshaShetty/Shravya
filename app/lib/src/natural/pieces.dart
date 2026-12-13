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
const firstPieceLength = 60;

final _sentenceEnd = RegExp(r'[.?!।॥]+["”’)]*\s+');
final _soft = RegExp(r'[,;:—]\s+|\s+');

/// [text] in pieces: sentences, cut to at most [max] letters (the first
/// to [first]). Pieces cover the text without gaps; spaces between them
/// belong to the piece before.
List<Piece> piecesOf(
  String text, {
  int max = pieceLength,
  int? first,
}) {
  final out = <Piece>[];
  var at = 0;
  final ends = [for (final m in _sentenceEnd.allMatches(text)) m.end];
  if (ends.isEmpty || ends.last != text.length) ends.add(text.length);
  for (final end in ends) {
    while (at < end) {
      final limit = out.isEmpty && first != null ? first : max;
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
