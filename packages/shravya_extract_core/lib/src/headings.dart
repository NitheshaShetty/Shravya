// Section marks for PDF (ST-05 plan 4.3, 4.4), as pure Dart over plain block
// facts, so it can be tested without PDFium. The PDF extractor feeds it the
// facts of each page's blocks and applies the marks it returns.
import 'package:meta/meta.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import 'sections.dart';
import 'text/numbering.dart';

/// What heading detection needs to know about one block.
@immutable
class StyledBlock {
  const StyledBlock({
    required this.text,
    required this.kind,
    required this.fontSize,
    required this.fontWeight,
    required this.lines,
    required this.top,
    required this.bottom,
    required this.pageHeight,
  });

  /// Normalised text, not empty.
  final String text;
  final BlockKind kind;
  final double fontSize;
  final int fontWeight;
  final int lines;

  /// Position on the page, in points from the top.
  final double top;
  final double bottom;
  final double pageHeight;

  /// In the top or bottom 8% of the page, where running headers and footers
  /// sit.
  bool get inMargin =>
      pageHeight > 0 &&
      (bottom <= 0.08 * pageHeight || top >= 0.92 * pageHeight);
}

// ---------------------------------------------------------------- outline

/// One PDF outline entry: depth 1 for top-level entries.
@immutable
class OutlineEntry {
  const OutlineEntry(this.title, this.depth, this.pageIndex);
  final String title;
  final int depth;

  /// 0-based target page, or -1 when it has none.
  final int pageIndex;
}

/// Matches a PDF outline to blocks, page by page (ST-05 spec 4.2).
class OutlineMarker {
  /// Keeps entries at depth 1 to 3 that point into the document, in order,
  /// without duplicates (same page and title).
  OutlineMarker(List<OutlineEntry> outline, int pageCount) {
    var lastPage = -1;
    final seen = <String>{};
    for (final e in outline) {
      // Some outlines hold control characters (a BEL after a number).
      final title = cutTitle(
        e.title.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' '),
      );
      if (e.depth < 1 || e.depth > 3 || title.isEmpty) continue;
      if (e.pageIndex < 0 || e.pageIndex >= pageCount) continue;
      if (e.pageIndex < lastPage) continue; // out of order
      if (!seen.add('${e.pageIndex}|${_key(title)}')) continue;
      lastPage = e.pageIndex;
      entries.add(OutlineEntry(title, e.depth, e.pageIndex));
    }
  }

  /// The entries kept.
  final List<OutlineEntry> entries = [];

  /// Usable with 2 or more entries (spec Q5).
  bool get usable => entries.length >= 2;

  int _next = 0;
  final List<OutlineEntry> _waiting = [];

  /// Entries whose page had no text, or no free block: they mark the first
  /// blocks of the next page with text (spec 5).
  final List<OutlineEntry> _carried = [];

  /// The marks for page [pageIndex]'s blocks (null where a block starts no
  /// section). Matched blocks should become headings: see [headings].
  ///
  /// [margin] says which blocks are in the page's header or footer band
  /// (ST-06): an entry never falls back to one, and matches one only when no
  /// other block on the page matches, so a running header is never taken
  /// for a section start.
  List<SectionStart?> marksFor(
    int pageIndex,
    List<String> blockTexts, {
    List<bool>? margin,
  }) {
    bool body(int i) => !(margin != null && i < margin.length && margin[i]);
    while (_next < entries.length && entries[_next].pageIndex <= pageIndex) {
      _waiting.add(entries[_next++]);
    }
    final marks = List<SectionStart?>.filled(blockTexts.length, null);
    headings = List<bool>.filled(blockTexts.length, false);
    if (blockTexts.isEmpty) {
      _carried.addAll(_waiting); // they wait for a page with text
      _waiting.clear();
      return marks;
    }
    // Each entry takes the first free block on the page that matches its
    // title, wherever it is: on two-column pages the reading order need not
    // follow the outline's order.
    final free = [
      for (var i = 0; i < blockTexts.length; i++)
        if (body(i)) i,
    ];
    if (free.isEmpty) {
      _carried.addAll(_waiting); // only margin text: wait for the next page
      _waiting.clear();
      return marks;
    }
    var first = 0;
    for (final e in _carried) {
      marks[free[first]] = SectionStart(e.title, e.depth, exactLevel: true);
      if (++first >= free.length) break;
    }
    _carried.clear();
    final unmatched = <OutlineEntry>[];
    for (final e in _waiting) {
      var at = -1;
      for (final pass in [true, false]) {
        for (var i = 0; i < blockTexts.length && at < 0; i++) {
          if (body(i) == pass &&
              marks[i] == null &&
              _matches(e.title, blockTexts[i])) {
            at = i;
          }
        }
      }
      if (at < 0) {
        unmatched.add(e);
        continue;
      }
      marks[at] = SectionStart(e.title, e.depth, exactLevel: true);
      headings[at] = true;
    }
    // An entry with no matching block takes the first free block; with
    // none left on the page, it waits for the next page with text.
    final carried = <OutlineEntry>[];
    for (final e in unmatched) {
      final at = free.firstWhere((i) => marks[i] == null, orElse: () => -1);
      if (at < 0) {
        carried.add(e);
        continue;
      }
      marks[at] = SectionStart(e.title, e.depth, exactLevel: true);
    }
    _waiting.clear();
    _carried.addAll(carried);
    return marks;
  }

  /// For the last [marksFor] call: which marked blocks matched their title
  /// (and so become `heading` blocks).
  List<bool> headings = const [];
}

String _key(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '');

/// The block starts with the title, or their starts agree for at least 80%
/// of the title (letters and digits only, case ignored).
bool _matches(String title, String block) {
  final t = _key(title), b = _key(block);
  if (t.isEmpty || b.isEmpty) return false;
  if (b.startsWith(t)) return true;
  var n = 0;
  while (n < t.length && n < b.length && t[n] == b[n]) {
    n++;
  }
  return n >= 0.8 * t.length;
}

// ---------------------------------------------------------------- detection

/// Heading detection for PDFs without a usable outline (ST-05 spec 4.3).
///
/// Call [learn] once with the first pages (the ones pending before the
/// first chunk is sent), then [marksFor] for every page in order, those
/// first pages included.
class HeadingDetector {
  double _bodySize = 0;
  int _bodyWeight = 400;
  List<double> _ranks = const [];
  final Map<String, int> _marginCounts = {};
  final Set<String> _running = {};
  final Set<String> _titles = {};

  /// Font size (rounded) to the level its numbered headings have.
  final Map<double, int> _numberedLevel = {};
  bool _learned = false;

  bool get learned => _learned;

  /// Learns the body style, the running text and the heading size ranks.
  void learn(List<List<StyledBlock>> pages) {
    final sizes = <double, int>{};
    final weights = <int, int>{};
    for (final page in pages) {
      for (final b in page) {
        final w = b.text.length;
        final s = _round(b.fontSize);
        sizes[s] = (sizes[s] ?? 0) + w;
        weights[b.fontWeight] = (weights[b.fontWeight] ?? 0) + w;
      }
    }
    _bodySize = sizes.isEmpty
        ? 0
        : sizes.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    _bodyWeight = weights.isEmpty
        ? 400
        : weights.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    for (final page in pages) {
      for (final b in page.where((b) => b.inMargin)) {
        final k = _marginKey(b.text);
        _marginCounts[k] = (_marginCounts[k] ?? 0) + 1;
      }
    }
    _running.addAll([
      for (final e in _marginCounts.entries)
        if (e.value >= 3) e.key,
    ]);
    final headingSizes = <double>{
      for (final page in pages)
        for (final b in page)
          if (_isHeading(b) && b.fontSize >= _bodySize * 1.15)
            _round(b.fontSize),
    }.toList()..sort((a, b) => b.compareTo(a));
    _ranks = headingSizes.take(3).toList();
    // Numbered headings set the size of each level. A document with 3 or
    // more of them "numbers its headings" (tuning, 2026-12-03).
    var numberedCount = 0;
    for (final page in pages) {
      for (final b in page) {
        final n = sectionNumbering(b.text);
        if (n == null || !_isHeading(b)) continue;
        numberedCount++;
        _numberedLevel.putIfAbsent(_round(b.fontSize), () => n);
      }
    }
    _numbersHeadings = numberedCount >= 3;
    _learned = true;
  }

  /// The document numbers its headings ("1 Introduction", "2.1 Data").
  bool _numbersHeadings = false;

  /// The marks for one page's blocks. Marked blocks should become headings.
  List<SectionStart?> marksFor(
    List<StyledBlock> page, {
    bool learning = false,
  }) {
    if (!learning) {
      // Running text found after the learning pages.
      for (final b in page.where((b) => b.inMargin)) {
        final k = _marginKey(b.text);
        final n = (_marginCounts[k] ?? 0) + 1;
        _marginCounts[k] = n;
        if (n >= 3) _running.add(k);
      }
    }
    final heading = [
      for (var i = 0; i < page.length; i++)
        _isHeading(page[i]) &&
            !_running.contains(_marginKey(page[i].text)) &&
            !(page[i].inMargin && _titles.contains(_key(page[i].text))) &&
            !_paragraphStart(page, i) &&
            _fitsNumbering(page[i]),
    ];
    // Front matter: on the first page with headings, a numbered or named
    // heading ("1 Introduction", "Abstract") with headings before it means
    // those are the title and author lines, not sections (as DOCX Title).
    if (_titles.isEmpty) {
      final first = [
        for (var i = 0; i < page.length; i++)
          if (heading[i] &&
              (sectionNumbering(page[i].text) != null ||
                  _named.hasMatch(page[i].text.trim())))
            i,
      ];
      if (first.isNotEmpty) {
        for (var i = 0; i < first.first; i++) {
          heading[i] = false;
        }
      }
    }
    return [
      for (var i = 0; i < page.length; i++) heading[i] ? _mark(page[i]) : null,
    ];
  }

  /// The first line of a paragraph, not a heading: the next block on the
  /// page carries on the sentence in lower case ("Soft-removal function.
  /// During training, if to" / "consider…").
  ///
  /// Only for unnumbered, unnamed blocks: a numbered heading is a heading
  /// whatever follows it in reading order (another column may come next).
  /// Unnumbered blocks are also not headings when they start in lower case,
  /// end with a joining word ("Convergences of MUSTuniform and"), list
  /// things with 2 or more commas, or continue a numbered heading of the
  /// same size just before them (its wrapped second line).
  static bool _paragraphStart(List<StyledBlock> page, int i) {
    final t = page[i].text.trim();
    if (sectionNumbering(t) != null || _named.hasMatch(t)) return false;
    if (_lowerStart.hasMatch(t)) return true;
    if (_joiningEnd.hasMatch(t)) return true;
    if (','.allMatches(t).length >= 2) return true;
    if (i > 0 &&
        sectionNumbering(page[i - 1].text.trim()) != null &&
        _round(page[i - 1].fontSize) == _round(page[i].fontSize) &&
        page[i - 1].fontWeight == page[i].fontWeight) {
      return true;
    }
    if (i + 1 >= page.length) return false;
    final next = page[i + 1].text.trimLeft();
    return next.isNotEmpty && _lowerStart.hasMatch(next);
  }

  /// In a document that numbers its headings, an unnumbered heading must be
  /// the size of a numbered one, or a usual named heading ("Abstract",
  /// "References"). Table and figure text is set in other sizes.
  bool _fitsNumbering(StyledBlock b) {
    if (!_numbersHeadings) return true;
    final t = b.text.trim();
    if (sectionNumbering(t) != null || _named.hasMatch(t)) return true;
    if (!_numberedLevel.containsKey(_round(b.fontSize))) return false;
    // An unnumbered heading among numbered ones is short and plain (round 4,
    // 2026-12-03): 2 to 10 words (not a run-in sentence or a lone table
    // label), fewer than 2 words with digits (not a table header row), and
    // not a question (a checklist item).
    final words = t.split(' ');
    if (words.length < 2 || words.length > 10) return false;
    if (words.where((w) => _digit.hasMatch(w)).length >= 2) return false;
    return !t.endsWith('?');
  }

  SectionStart _mark(StyledBlock b) {
    _titles.add(_key(b.text));
    final size = _round(b.fontSize);
    final numbered = sectionNumbering(b.text);
    if (numbered != null) {
      _numberedLevel.putIfAbsent(size, () => numbered);
      return SectionStart(b.text, numbered);
    }
    // The usual named headings are top level.
    if (_named.hasMatch(b.text.trim())) return SectionStart(b.text, 1);
    // An unnumbered heading takes the level of the numbered headings in its
    // font size, when there are any.
    return SectionStart(b.text, _numberedLevel[size] ?? _rankLevel(b));
  }

  int _rankLevel(StyledBlock b) {
    final s = _round(b.fontSize);
    if (_ranks.isEmpty || s >= _ranks.first) return 1;
    if (s < _ranks.last) return 3;
    var best = 0;
    for (var i = 1; i < _ranks.length; i++) {
      if ((_ranks[i] - s).abs() < (_ranks[best] - s).abs()) best = i;
    }
    return best + 1;
  }

  /// The rules of spec 4.3.
  bool _isHeading(StyledBlock b) {
    if (b.kind != BlockKind.paragraph && b.kind != BlockKind.heading) {
      return false;
    }
    final t = b.text.trim();
    final words = t.split(' ').length;
    if (words > 15 || b.lines > 2) return false;
    if (!_letter.hasMatch(t)) return false;
    if (_onlyNumber.hasMatch(t)) return false;
    if (_caption.hasMatch(t)) return false;
    if (_contentsLine.hasMatch(t)) return false;
    if (RegExp(r'[,:;]$').hasMatch(t)) return false;
    if (t.endsWith('.') && !_numberDot.hasMatch(t)) return false;
    // A sentence ends inside: a bold run-in lead and its text
    // ("Training the Contribution Predictors. The CPs").
    if (_sentenceInside.hasMatch(t)) return false;
    if (!_wordy(t)) return false;
    if (_bodySize <= 0) return false;
    // Sizes are compared after rounding to half a point, so the same file
    // gives the same headings on every PDFium build (Linux, Android, macOS,
    // iOS report sizes that differ in the last decimals).
    final size = _round(b.fontSize);
    final larger = size >= _round(1.15 * _bodySize);
    final bolder = b.fontWeight >= 600 && _bodyWeight < 600;
    final numbered =
        sectionNumbering(t) != null &&
        size >= _bodySize &&
        (larger || b.fontWeight >= 600);
    return larger || bolder || numbered;
  }

  /// Text made of words, not a diagram's labels ("A _ C _ E", "B D",
  /// "<s> A B C"): at least one word of 3 or more letters, and at least half
  /// the words with 2 or more letters.
  static bool _wordy(String t) {
    final words = t.split(' ');
    var long = 0, some = 0;
    for (final w in words) {
      final letters = _letter.allMatches(w).length;
      if (letters >= 3) long++;
      if (letters >= 2) some++;
    }
    return long >= 1 && some * 2 >= words.length;
  }
}

double _round(double size) => (size * 2).round() / 2;

/// Digits replaced, so "Page 3" and "Page 4" count as the same footer.
String _marginKey(String text) =>
    _key(text).replaceAll(RegExp(r'[0-9०-९]+'), '#');

final _letter = RegExp(r'\p{L}', unicode: true);
final _lowerStart = RegExp(r'^\p{Ll}', unicode: true);
final _digit = RegExp(r'\d');
final _joiningEnd = RegExp(
  r'\s(and|or|of|the|to|a|an|in|for|with|on|by|as|from|at|vs\.?)$',
  caseSensitive: false,
);
final _sentenceInside = RegExp(r'\p{Ll}{2}[.!?]\s+\p{Lu}', unicode: true);

/// The usual unnumbered top-level headings.
final _named = RegExp(
  r'^(Abstract|References|Bibliography|Acknowledge?ments?|Appendix|Appendices|'
  r'Limitations?|Ethics Statement|Ethical Considerations|Broader Impacts?|'
  r'Conclusions?|Introduction|Summary|Executive Summary|Preface|Foreword|'
  r'Glossary)$',
  caseSensitive: false,
);
final _onlyNumber = RegExp(r'^[\divxlcIVXLC.\-–—\s]+$');
final _caption = RegExp(
  r'^(Figure|Fig\.|Table|Chart|Exhibit|Box|चित्र|तालिका)\s*[\dIVX]',
);

/// A contents line: dot leaders or an ellipsis before a page number.
final _contentsLine = RegExp(r'(\.\s*){3,}\s*\d+$|…\s*\d+$');

/// "2." alone or "2.1." at the start: a numbered heading's own dot.
final _numberDot = RegExp(r'^[\d.]+\.$');
