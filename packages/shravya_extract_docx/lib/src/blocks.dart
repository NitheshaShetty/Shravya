import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:xml/xml.dart';

import 'body_reader.dart';
import 'numbering.dart';
import 'styles.dart';

/// Why a new page starts before a piece of text.
enum BreakKind {
  /// The author's page break, page-break-before, or a new-page section.
  explicit,

  /// Where Word last laid out a new page (`w:lastRenderedPageBreak`).
  rendered,
}

/// Part of a block's text, with any page break just before it. A paragraph
/// with breaks inside it has several pieces (plan 4.4).
class Piece {
  const Piece(this.text, {this.breakBefore});

  /// Normalised text; may be empty (a break with no text after it).
  final String text;
  final BreakKind? breakBefore;
}

/// Size facts for one table cell, for the page estimate.
class CellMetrics {
  const CellMetrics(this.chars, this.widthTwips, this.paragraphs);
  final int chars;
  final int? widthTwips;
  final int paragraphs;
}

/// What the paginator receives, in document order.
sealed class DocEvent {}

/// One paragraph, list item, heading or table row, before pagination.
class DocBlock extends DocEvent {
  DocBlock({
    required this.kind,
    required this.pieces,
    required this.style,
    required this.fontSizePt,
    this.headingLevel,
    this.cells,
    this.rowHeightPt,
    this.exactRowHeight = false,
    this.hasDrawing = false,
    this.unmarked = false,
    this.drawingPt = 0,
    this.drawingWidthPt = 0,
  });

  /// The tallest in-line picture, and the pictures' total width, in points.
  final double drawingPt;
  final double drawingWidthPt;

  /// The paragraph holds a picture or shape.
  final bool hasDrawing;

  /// Word records no page marks here (a table of contents): pages are
  /// estimated even when the rest follows Word's layout.
  final bool unmarked;

  final BlockKind kind;
  final List<Piece> pieces;
  final ParaStyle style;
  final double fontSizePt;

  /// 0 for Title, 1 to 9 for Heading 1 to 9 (kept outside the map).
  final int? headingLevel;

  /// Set for table rows.
  final List<CellMetrics>? cells;

  /// A table row's set height (`w:trHeight`): the minimum, or exact.
  final double? rowHeightPt;
  final bool exactRowHeight;

  String get text =>
      pieces.map((p) => p.text).where((t) => t.isNotEmpty).join(' ');
  bool get isEmpty => pieces.every((p) => p.text.isEmpty);
}

/// The end of a section: its settings apply to the blocks before it.
class SectionEnd extends DocEvent {
  SectionEnd(this.sectPr, {required this.isFinal});
  final XmlElement sectPr;
  final bool isFinal;
}

/// Turns body items into paginator events (spec 4.2, 4.4; plan 4.3, 4.5).
class BlockBuilder {
  BlockBuilder(this.styles, this.numbering);

  final StyleSheet styles;
  final Numbering numbering;

  /// Characters dropped by normalisation as unmapped (should stay 0 for DOCX).
  int unmapped = 0;

  /// A section end waiting for the text boxes anchored in the paragraph
  /// that ends the section: they are on that section's last page.
  XmlElement? _pendingSection;

  Iterable<DocEvent> events(BodyItem item) sync* {
    final isBox = item is ParaItem && item.inTextBox;
    if (!isBox && _pendingSection != null) {
      yield SectionEnd(_pendingSection!, isFinal: false);
      _pendingSection = null;
    }
    switch (item) {
      case ParaItem():
        yield _paragraph(item);
        final sect = item.sectPr;
        if (sect != null && !item.inTextBox) _pendingSection = sect;
      case TableItem():
        yield* _table(item);
      case FinalSection():
        yield SectionEnd(item.sectPr, isFinal: true);
    }
  }

  DocBlock _paragraph(ParaItem p) {
    final style = styles.forParagraph(p.styleId, p.pPr);
    final level = style.headingLevel;
    final isList = numbering.isList(style.numId);
    final label = isList ? numbering.label(style.numId!, style.ilvl) : '';
    final kind = level != null
        ? BlockKind.heading
        : (isList ? BlockKind.listItem : BlockKind.paragraph);

    // Split the raw text at its breaks first, then normalise each piece, so
    // break positions stay right.
    final pieces = <Piece>[];
    var from = 0;
    BreakKind? pending = style.pageBreakBefore ? BreakKind.explicit : null;
    final breaks = [...p.breaks]..sort((a, b) => a.offset.compareTo(b.offset));
    for (final b in breaks) {
      final seg = _norm(p.text.substring(from, b.offset));
      final kind = b.rendered ? BreakKind.rendered : BreakKind.explicit;
      if (seg.isNotEmpty) {
        pieces.add(Piece(seg, breakBefore: pending));
        pending = kind;
      } else if (pending == BreakKind.explicit && kind == BreakKind.explicit) {
        // Two page breaks with nothing between them: an empty page.
        pieces.add(const Piece('', breakBefore: BreakKind.explicit));
      } else {
        // Breaks at the same place count once; explicit wins.
        pending = pending == BreakKind.explicit ? pending : kind;
      }
      from = b.offset;
    }
    pieces.add(Piece(_norm(p.text.substring(from)), breakBefore: pending));
    if (label.isNotEmpty) {
      final i = pieces.indexWhere((x) => x.text.isNotEmpty);
      if (i >= 0) {
        pieces[i] = Piece(
          '$label ${pieces[i].text}',
          breakBefore: pieces[i].breakBefore,
        );
      }
    }
    return DocBlock(
      kind: kind,
      pieces: _mergeEmpty(pieces),
      style: style,
      fontSizePt: p.maxRunPt ?? style.fontSizePt,
      headingLevel: level,
      hasDrawing: p.hasDrawing,
      unmarked: p.inToc,
      drawingPt: p.drawingPt,
      drawingWidthPt: p.drawingWidthPt,
    );
  }

  /// Drops empty pieces that carry no break, keeping at least one piece.
  List<Piece> _mergeEmpty(List<Piece> pieces) {
    final kept = [
      for (final x in pieces)
        if (x.text.isNotEmpty || x.breakBefore != null) x,
    ];
    return kept.isEmpty ? [const Piece('')] : kept;
  }

  Iterable<DocEvent> _table(TableItem t) sync* {
    final oneRow = t.rows.length == 1;
    final oneColumn = t.rows.every((r) => r.cells.length <= 1);
    if (oneRow || oneColumn) {
      // A layout table: read its cells as ordinary content (spec 4.4).
      for (final r in t.rows) {
        for (final c in r.cells) {
          if (c.vMerge == 'continue') continue;
          for (final item in c.content) {
            yield* events(item);
          }
        }
      }
      return;
    }
    for (final r in t.rows) {
      yield _row(r, t.gridTwips);
    }
  }

  /// One table row. Where Word's layout splits the row over pages, it has
  /// one piece per page: each cell's text is cut at Word's marks, and piece j
  /// joins every cell's part j. Estimate mode joins them again (the
  /// paginator), so there a row stays whole (spec 4.4).
  DocBlock _row(RowItem r, List<int> grid) {
    final metrics = <CellMetrics>[];
    // segments[j] = the cells' texts on the j-th page of this row.
    final segments = <List<String>>[[]];
    final boundary = <int, BreakKind>{};
    var size = 0.0;
    var col = 0;
    for (final c in r.cells) {
      // The cell's width from the grid columns it spans; its own width (in
      // twips) only when the grid doesn't cover it.
      final span = c.span < 1 ? 1 : c.span;
      int? width;
      if (col + span <= grid.length) {
        width = 0;
        for (var g = col; g < col + span; g++) {
          width = width! + grid[g];
        }
        if (width == 0) width = null;
      }
      width ??= c.widthTwips;
      col += span;
      if (c.vMerge == 'continue') continue;
      final parts = <int, List<String>>{};
      var seg = 0;
      var cellText = false;
      var chars = 0;
      var paragraphs = 0;
      void add(String t) {
        if (t.isEmpty) return;
        (parts[seg] ??= []).add(t);
        chars += t.length + 1;
        cellText = true;
      }

      for (final item in c.content) {
        if (item is! ParaItem) {
          _cellTexts(item).forEach(add);
          continue;
        }
        paragraphs++;
        final s = styles.forParagraph(item.styleId, item.pPr);
        final pt = item.maxRunPt ?? s.fontSizePt;
        if (pt > size) size = pt;
        // Cell paragraphs still advance list counters.
        if (numbering.isList(s.numId)) numbering.label(s.numId!, s.ilvl);
        final breaks = [...item.breaks]
          ..sort((a, b) => a.offset.compareTo(b.offset));
        var from = 0;
        for (final b in breaks) {
          add(_norm(item.text.substring(from, b.offset)));
          from = b.offset;
          // Only a mark after text in this cell starts the cell's next page.
          // A mark before any text in the cell is the row's start (handled by
          // breakAtStart), or Word's companion of a boundary another cell
          // already marks: both stay on this part (measured against Word's
          // page counts on the corpus, ST-03 F1).
          if (!cellText) continue;
          seg++;
          final kind = b.rendered ? BreakKind.rendered : BreakKind.explicit;
          if (boundary[seg] != BreakKind.explicit) boundary[seg] = kind;
        }
        add(_norm(item.text.substring(from)));
      }
      final lastSeg = parts.keys.fold<int>(seg, (m, k) => k > m ? k : m);
      while (segments.length <= lastSeg) {
        segments.add([]);
      }
      for (final e in parts.entries) {
        segments[e.key].add(e.value.join(' '));
      }
      metrics.add(CellMetrics(chars, width, paragraphs < 1 ? 1 : paragraphs));
    }
    final style = styles.style(null);
    return DocBlock(
      kind: BlockKind.tableRow,
      pieces: [
        for (var j = 0; j < segments.length; j++)
          Piece(
            segments[j].join(', '),
            breakBefore: j == 0 ? _kind(r.breakAtStart) : boundary[j],
          ),
      ],
      style: style,
      fontSizePt: size == 0 ? style.fontSizePt : size,
      cells: metrics,
      rowHeightPt: r.heightTwips == null ? null : r.heightTwips! / 20,
      exactRowHeight: r.exactHeight,
    );
  }

  static BreakKind? _kind(bool? explicit) => explicit == null
      ? null
      : (explicit ? BreakKind.explicit : BreakKind.rendered);

  /// Text of one cell item: a paragraph, or a nested table flattened row by
  /// row.
  Iterable<String> _cellTexts(BodyItem item) sync* {
    switch (item) {
      case ParaItem():
        yield _norm(item.text);
      case TableItem():
        for (final r in item.rows) {
          final cells = [
            for (final c in r.cells)
              if (c.vMerge != 'continue')
                [for (final i in c.content) ..._cellTexts(i)]
                    .where((t) => t.isNotEmpty)
                    .join(' '),
          ].where((t) => t.isNotEmpty);
          if (cells.isNotEmpty) yield cells.join(', ');
        }
      case FinalSection():
        break;
    }
  }

  String _norm(String raw) {
    final n = normalizeBlockText(raw);
    unmapped += n.unmapped;
    return n.text;
  }
}
