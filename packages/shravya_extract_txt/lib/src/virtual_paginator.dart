// Virtual pages (ST-04 spec 4.3, plan 4.4): about 400 words each, breaking
// only between sentences. The paginator holds only the current page (at most
// `maxWords` words), so memory stays small whatever the file size. The same
// events and settings always give the same pages.
import 'package:meta/meta.dart';
import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';

import 'paragraphs.dart';
import 'probe.dart';

/// Page size settings (spec 4.3, Q5). Passed to the `TxtExtractor`
/// constructor, so the shared `ExtractionOptions` stay unchanged.
@immutable
class VirtualPageSettings {
  const VirtualPageSettings({
    this.targetWords = 400,
    this.closeEnoughWords = 350,
    this.maxWords = 800,
  }) : assert(targetWords > 0),
       assert(closeEnoughWords <= targetWords),
       assert(maxWords >= targetWords);

  /// The page size aimed for.
  final int targetWords;

  /// A paragraph that ends at or past this many words ends the page.
  final int closeEnoughWords;

  /// With no sentence end, a page is forced to break by here.
  final int maxWords;
}

/// One word on the current page, or the end of a paragraph.
sealed class _Item {}

class _Word extends _Item {
  _Word(this.text, {required this.lineStart, required this.sentenceEnd});
  final String text;

  /// The first word of a line in the file.
  final bool lineStart;

  /// The word ends a sentence (shared rule, `sentenceEnds`).
  final bool sentenceEnd;
}

class _End extends _Item {
  _End({required this.chapter, this.pageNumber = false});

  /// The paragraph is only a page number (ST-06 spec 4.3, Q4).
  final bool pageNumber;

  /// The paragraph just ended is a chapter line (ST-05 spec 4.5). Cleared
  /// again if it turns out to be part of a contents list.
  bool chapter;

  /// The block made for this paragraph's last part, once its page closed.
  PendingBlock<void>? block;
}

/// Turns [TextEvent]s into pages of blocks, calling [onPage] for each.
class VirtualPaginator {
  VirtualPaginator(this.settings, this.mode, this.onPage);

  final VirtualPageSettings settings;
  final ParagraphMode mode;
  final void Function(List<PendingBlock<void>> blocks) onPage;

  /// Pages sent so far.
  int pages = 0;

  /// Characters dropped by normalisation as unmapped (U+FFFD and the like).
  int unmapped = 0;

  final List<_Item> _page = [];
  int _words = 0;

  /// The current page starts in the middle of a paragraph carried over
  /// from the page before.
  bool _midParagraph = false;

  /// Undo actions for the chapter lines since the last other paragraph. A
  /// run of 2 or more chapter lines in a row is a contents list, not
  /// chapters: their marks are taken back (the pages are still pending).
  final List<void Function()> _run = [];

  /// The last block sent, when it was marked `continues: true` because the
  /// page closed right after its last word, before its paragraph end was
  /// seen. A paragraph end arriving next clears the flag; ChunkAssembler
  /// allows that until the next page is added.
  PendingBlock<void>? _dangling;

  /// Word counts on this page where the page could end, in order. Negative
  /// for a paragraph end (so `-350` is a paragraph end after 350 words).
  final List<int> _stops = [];

  void add(TextEvent e) {
    switch (e) {
      case LineText(:final text):
        final norm = normalizeBlockText(text);
        unmapped += norm.unmapped;
        final words = norm.text;
        if (words.isEmpty) return;
        var first = true;
        for (final w in words.split(' ')) {
          _addWord(_Word(w, lineStart: first, sentenceEnd: _endsSentence(w)));
          first = false;
        }
      case ParagraphEnd():
        _addEnd();
      case PageBreak():
        if (_words > 0) _closeAt(_page.length);
    }
  }

  /// Sends the last page. A file with no words gets one empty page.
  void finish() {
    _endRun();
    if (_words > 0) _closeAt(_page.length);
    if (pages == 0) _send(const []);
  }

  void _addWord(_Word w) {
    _dangling = null;
    _page.add(w);
    _words++;
    if (w.sentenceEnd) _stop(_words, paragraphEnd: false);
    if (_words >= settings.maxWords) _force();
  }

  void _addEnd() {
    if (_page.isEmpty) {
      // The paragraph ended exactly where the last page closed, so this
      // page starts with a new paragraph after all.
      _midParagraph = false;
      final d = _dangling;
      if (d != null) {
        d.continues = false;
        // A chapter line whose page closed on its full stop (ST-05 4.6).
        if (isChapterLine(d.text)) {
          _markChapter(d);
          _run.add(() => _unmark(d));
        } else if (isPageNumber(d.text)) {
          d.role = BlockRole.pageNumber; // ST-06; it does not end a run
        } else {
          _endRun();
        }
      }
      _dangling = null;
      return;
    }
    if (_page.last is _End) return;
    // A chapter line has at most [maxChapterLineWords] words (spec 4.5), so
    // look back no further than that, and build its text only when the first word is
    // a chapter word. This runs at every paragraph end, so it stays cheap.
    var from = _page.length;
    while (from > 0 &&
        _page[from - 1] is _Word &&
        _page.length - from <= maxChapterLineWords) {
      from--;
    }
    final short = from == 0 || _page[from - 1] is! _Word;
    final whole = short && (from > 0 || !_midParagraph);
    _midParagraph = false;
    var chapter = false;
    if (whole && _chapterWords.contains((_page[from] as _Word).text)) {
      final text = [for (final w in _page.skip(from)) (w as _Word).text]
          .join(' ');
      chapter = isChapterLine(text);
    }
    // A paragraph that is only a page number (ST-06 spec 4.3): at most 6
    // words, so this stays cheap too.
    var pageNumber = false;
    if (whole && !chapter && _page.length - from <= 6) {
      pageNumber = isPageNumber(
        [for (final w in _page.skip(from)) (w as _Word).text].join(' '),
      );
    }
    final end = _End(chapter: chapter, pageNumber: pageNumber);
    if (pageNumber) {
      // A page-number line between contents entries does not end their run.
    } else if (end.chapter) {
      _run.add(() {
        end.chapter = false;
        final b = end.block;
        if (b != null) _unmark(b);
      });
    } else {
      _endRun();
    }
    _page.add(end);
    final last = (_page[_page.length - 2] as _Word);
    // In line mode a line end is a place to break only after a sentence end
    // (plan 4.4, step 4); in blank-line mode every paragraph end is.
    if (mode == ParagraphMode.blankLines || last.sentenceEnd) {
      _stop(_words, paragraphEnd: true);
    }
  }

  /// Records a place the page could end, and closes the page when it is
  /// time (plan 4.4, steps 2 and 3).
  void _stop(int at, {required bool paragraphEnd}) {
    if (_stops.isNotEmpty && _stops.last.abs() == at) _stops.removeLast();
    _stops.add(paragraphEnd ? -at : at);
    final t = settings.targetWords;
    if (paragraphEnd && at >= settings.closeEnoughWords && at <= t) {
      return _closeAtWords(at);
    }
    if (at < t) return;
    final before = _bestBefore();
    if (before != null && t - before < at - t) return _closeAtWords(before);
    _closeAtWords(at);
  }

  /// The last place to break before the target, if it leaves at least half
  /// a page.
  int? _bestBefore() {
    for (final s in _stops.reversed) {
      final at = s.abs();
      if (at >= settings.targetWords) continue;
      return at * 2 >= settings.targetWords ? at : null;
    }
    return null;
  }

  /// No sentence end in reach by `maxWords` (spec 4.3): the last place to
  /// break before the target if there is one, else the last line break past
  /// half a page, else here.
  void _force() {
    final before = _bestBefore();
    if (before != null) return _closeAtWords(before);
    var words = 0, lineBreak = 0;
    for (final item in _page) {
      if (item is! _Word) continue;
      if (item.lineStart && words * 2 >= settings.targetWords) {
        lineBreak = words;
      }
      words++;
    }
    _closeAtWords(lineBreak > 0 ? lineBreak : _words);
  }

  /// Closes the page after [words] words.
  void _closeAtWords(int words) {
    var seen = 0;
    var i = 0;
    while (i < _page.length && seen < words) {
      if (_page[i] is _Word) seen++;
      i++;
    }
    // Keep a paragraph end that follows straight away on this page.
    if (i < _page.length && _page[i] is _End) i++;
    _closeAt(i);
  }

  /// Sends the items before [index] as a page, and feeds the rest again.
  void _closeAt(int index) {
    final rest = _page.sublist(index);
    final blocks = <PendingBlock<void>>[];
    final words = <String>[];
    for (final item in _page.take(index)) {
      if (item is _Word) {
        words.add(item.text);
      } else if (words.isNotEmpty) {
        final b = PendingBlock<void>(BlockKind.paragraph, words.join(' '));
        if (item is _End) {
          if (item.chapter) _markChapter(b);
          if (item.pageNumber) b.role = BlockRole.pageNumber;
          item.block = b;
        }
        blocks.add(b);
        words.clear();
      }
    }
    if (words.isNotEmpty) {
      // The paragraph carries on over the page (ST-01 4.3).
      final b = PendingBlock<void>(
        BlockKind.paragraph,
        words.join(' '),
        continues: true,
      );
      blocks.add(b);
      if (rest.isEmpty) _dangling = b;
    }
    _page.clear();
    _stops.clear();
    _words = 0;
    _midParagraph = words.isNotEmpty;
    _send(blocks);
    for (final item in rest) {
      if (item is _Word) {
        _addWord(item);
      } else {
        _addEnd();
      }
    }
  }

  /// Makes [b] a heading that starts a level-1 section (ST-05 spec 4.5).
  void _markChapter(PendingBlock<void> b) {
    b.kind = BlockKind.heading;
    b.startsSection = SectionStart(_chapterTitle(b.text), 1);
  }

  void _unmark(PendingBlock<void> b) {
    b.kind = BlockKind.paragraph;
    b.startsSection = null;
  }

  /// A paragraph that is not a chapter line ends a run of chapter lines.
  void _endRun() {
    if (_run.length >= 2) {
      for (final undo in _run) {
        undo();
      }
    }
    _run.clear();
  }

  void _send(List<PendingBlock<void>> blocks) {
    pages++;
    onPage(blocks);
  }
}

/// Characters that can end a word that ends a sentence.
final _endChars = RegExp(r'''[.!?।][")'\]”’]*$''');

bool _endsSentence(String word) =>
    _endChars.hasMatch(word) && sentenceEnds('$word x').isNotEmpty;

/// The words a chapter line can start with (spec 4.5).
const _chapterWords = {
  'Chapter', 'CHAPTER', 'Part', 'PART', 'Book', 'BOOK', 'अध्याय', //
};

/// A chapter line's title, without a closing bracket left over from markup
/// around it ("Chapter I.]" in "[Illustration: … Chapter I.]").
String _chapterTitle(String text) {
  var t = text;
  if (t.endsWith(']') && !t.contains('[')) t = t.substring(0, t.length - 1);
  if (t.endsWith(')') && !t.contains('(')) t = t.substring(0, t.length - 1);
  return t.trimRight();
}
