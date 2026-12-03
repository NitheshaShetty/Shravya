import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';

import 'blocks.dart';
import 'layout_model.dart';
import 'section_props.dart';

/// How page boundaries are found (spec 4.3, Q5; plan 4.4).
enum PaginationMode {
  /// Word's last layout when the file has it, else the estimate.
  auto,

  /// Always estimate, ignoring Word's layout (for measuring the estimate).
  estimateOnly,
}

/// What started the current page.
enum _Start { document, explicit, rendered, overflow, section }

/// A block placed on the current page, kept with its height so keep-with-next
/// can move it.
class _Placed {
  _Placed(this.block, this.height, {required this.keepNext});
  final PendingBlock<int> block;
  final double height;
  final bool keepNext;
}

/// Splits the document into approximate pages (plan 4.4, D2 to D5).
///
/// Feed [add] the block events in document order; each finished page goes
/// to [onPage]. Call [finish] at the end.
class Paginator {
  Paginator({
    required this.useRendered,
    required this.sections,
    required this.onPage,
    this.model = const LayoutModel(),
  });

  /// True: pages follow Word's rendered breaks and explicit breaks only.
  /// False: explicit breaks plus the space estimate.
  final bool useRendered;

  /// Section settings in order (from [scanSections]).
  final List<SectionProps> sections;
  final void Function(List<PendingBlock<int>> blocks, bool pictures) onPage;
  final LayoutModel model;

  final List<_Placed> _page = [];
  double _used = 0;
  _Start _start = _Start.document;
  int _section = 0;
  int pages = 0;

  SectionProps get _props => _section < sections.length
      ? sections[_section]
      : (sections.isEmpty ? SectionProps.fallback : sections.last);

  double get _height => _props.flowHeightPt;

  bool get _hasText => _page.isNotEmpty;

  /// A picture with no text: content on the page (Word marks the next page).
  bool _picture = false;

  /// With Word's layout: estimated height of paragraph text on this page.
  double _textUsed = 0;

  void add(DocEvent e) {
    switch (e) {
      case SectionEnd():
        _section++;
        // A section's own type says how it starts. Its sectPr comes at its
        // end, so the scan done up front supplies it here.
        if (!e.isFinal && _props.startsNewPage && (_hasText || _used > 0)) {
          _newPage(_Start.section);
        }
      case DocBlock():
        _block(e);
    }
  }

  void finish() {
    if (_page.isNotEmpty || _used > 0 || pages == 0) _closePage();
  }

  void _block(DocBlock b) {
    final keepNext = b.style.keepNext || b.kind == BlockKind.heading;
    final pieces = _estimateRow(b) ?? b.pieces;
    // Index of the last piece with text: its part never gets `continues`.
    final lastText = pieces.lastIndexWhere((p) => p.text.isNotEmpty);
    for (var i = 0; i < pieces.length; i++) {
      final piece = pieces[i];
      if (piece.breakBefore != null) _pageBreak(piece.breakBefore!);
      final continues = i < lastText;
      if (b.isEmpty) {
        if (b.hasDrawing) _picture = true;
        // Empty paragraphs hold no text but take a line of space.
        if (i == 0) _used += model.blockHeight(b, _props);
        continue;
      }
      if (piece.text.isEmpty) continue;
      _place(b, piece.text, continues: continues, keepNext: keepNext);
    }
  }

  /// In estimate mode a table row stays whole (spec 4.4): its parts are
  /// joined, keeping only explicit breaks (before it, or after it).
  List<Piece>? _estimateRow(DocBlock b) {
    if (useRendered || b.kind != BlockKind.tableRow || b.pieces.length < 2) {
      return null;
    }
    final first = b.pieces.first.breakBefore;
    final after = b.pieces
        .skip(1)
        .any((p) => p.breakBefore == BreakKind.explicit);
    return [
      Piece(
        b.pieces.map((p) => p.text).where((t) => t.isNotEmpty).join(' '),
        breakBefore: first == BreakKind.explicit ? first : null,
      ),
      if (after) const Piece('', breakBefore: BreakKind.explicit),
    ];
  }

  void _pageBreak(BreakKind kind) {
    switch (kind) {
      case BreakKind.rendered:
        if (!useRendered) return;
        // Word marks the first line of every page, including pages that an
        // explicit break already started: only break if text came first.
        if (_hasText || _picture) _newPage(_Start.rendered);
      case BreakKind.explicit:
        if (_hasText || _used > 0 || _picture) {
          _newPage(_Start.explicit);
        } else if (_start == _Start.explicit || _start == _Start.document) {
          // Two page breaks with nothing between: an empty page.
          _newPage(_Start.explicit);
        }
      // A page just started by a rendered break, overflow or section
      // start: the explicit break is the same page start.
    }
  }

  /// Places [text] of block [b] on the current page, splitting it across
  /// pages in estimate mode when it doesn't fit.
  void _place(
    DocBlock b,
    String text, {
    required bool continues,
    required bool keepNext,
  }) {
    if (useRendered && !b.unmarked) {
      // Word's layout decides; heights are still tracked, so an unmarked
      // stretch (a table of contents) starting mid-page is estimated from
      // the right place.
      final h = b.cells != null
          ? model.blockHeight(b, _props)
          : model.paragraphHeight(b, text, _props) +
                model.pictureHeight(b, _props);
      // Word doesn't always record a mark: when far more than a page has
      // built up since the last page start, start one here.
      // Only paragraph text counts: table heights are estimated less well,
      // and Word marks table rows reliably.
      if (b.cells == null) {
        if (_hasText &&
            _textUsed + h > model.tuning.missingMarkFactor * _height) {
          _newPage(_Start.overflow);
        }
        _textUsed += h;
      }
      _put(b, text, continues: continues, height: h, keepNext: false);
      return;
    }
    var rest = text;
    var guard = 0;
    while (rest.isNotEmpty && guard++ < 10000) {
      final props = _props;
      final h = b.cells != null
          ? model.blockHeight(b, props)
          : model.paragraphHeight(b, rest, props) +
                (identical(rest, text) ? model.pictureHeight(b, props) : 0);
      final free = _height - _used;
      if (h <= free) {
        _put(b, rest, continues: continues, height: h, keepNext: keepNext);
        return;
      }
      final pageEmpty = !_hasText && _used == 0;
      final unsplittable =
          b.kind == BlockKind.heading || b.kind == BlockKind.tableRow;
      if (unsplittable || free < 0.15 * _height) {
        if (pageEmpty) {
          // Taller than a whole page and can't split: it gets its own page.
          _put(b, rest, continues: continues, height: h, keepNext: keepNext);
          return;
        }
        _overflow();
        continue;
      }
      final fit = model.charsThatFit(b, free, props);
      final cut = splitPoint(rest, fit, allowWordBreak: pageEmpty);
      if (cut == null) {
        if (pageEmpty) {
          _put(b, rest, continues: continues, height: h, keepNext: keepNext);
          return;
        }
        _overflow();
        continue;
      }
      _put(
        b,
        rest.substring(0, cut).trimRight(),
        continues: true,
        height: free,
        keepNext: false,
      );
      rest = rest.substring(cut).trimLeft();
      _overflow();
    }
  }

  void _put(
    DocBlock b,
    String text, {
    required bool continues,
    required double height,
    required bool keepNext,
  }) {
    // Heading 1 to 3 start a section (ST-05 spec 4.4); only the first part
    // of a heading split over pages carries the mark.
    final level = b.headingLevel;
    final starts =
        level != null && level >= 1 && level <= 3 && !identical(b, _lastMarked);
    if (starts) _lastMarked = b;
    _page.add(
      _Placed(
        PendingBlock(
          b.kind,
          text,
          continues: continues,
          extra: b.headingLevel,
          startsSection: starts
              ? SectionStart(normalizeBlockText(b.text).text, level)
              : null,
        ),
        height,
        keepNext: keepNext,
      ),
    );
    _used += height;
  }

  /// The last heading block given a section mark.
  DocBlock? _lastMarked;

  /// A new page because the current one is full. Headings (keep with next)
  /// at the bottom move along with what follows them.
  void _overflow() {
    final carried = <_Placed>[];
    while (_page.isNotEmpty &&
        _page.last.keepNext &&
        carried.length + 1 < _page.length) {
      carried.insert(0, _page.removeLast());
    }
    for (final c in carried) {
      _used -= c.height;
    }
    _newPage(_Start.overflow);
    for (final c in carried) {
      _page.add(c);
      _used += c.height;
    }
  }

  void _newPage(_Start why) {
    _closePage();
    _start = why;
  }

  void _closePage() {
    onPage([for (final p in _page) p.block], _picture);
    pages++;
    _page.clear();
    _used = 0;
    _textUsed = 0;
    _picture = false;
  }
}

/// Where to split [text] so the first part has at most [maxChars]
/// characters: after the last sentence end that fits (spec 4.3). With
/// [allowWordBreak], falls back to the last space when no sentence end fits
/// (a single sentence longer than a page). Null when nothing fits.
int? splitPoint(String text, int maxChars, {bool allowWordBreak = false}) {
  if (maxChars <= 0) return null;
  int? best;
  for (final end in sentenceEnds(text)) {
    if (end > maxChars) break;
    if (end < text.length) best = end;
  }
  if (best != null || !allowWordBreak) return best;
  final space = text.lastIndexOf(
    ' ',
    maxChars < text.length ? maxChars : text.length - 1,
  );
  return space > 0 ? space + 1 : null;
}
