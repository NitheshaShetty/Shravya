import 'package:xml/xml.dart';
import 'package:xml/xml_events.dart';

/// WordprocessingML (transitional), markup compatibility and math namespaces.
const _w = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
const _mc = 'http://schemas.openxmlformats.org/markup-compatibility/2006';
const _m = 'http://schemas.openxmlformats.org/officeDocument/2006/math';
const _wp =
    'http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing';

/// Something read from the document body, in document order (plan 4.3).
sealed class BodyItem {}

/// A page break inside a paragraph's text: explicit (`w:br type=page`) or
/// where Word last laid out a new page (`w:lastRenderedPageBreak`).
class BreakMark {
  const BreakMark(this.offset, {required this.rendered});

  /// Character offset into [ParaItem.text] where the new page starts.
  final int offset;
  final bool rendered;
}

/// One paragraph: raw text (not yet normalised), its properties, and the
/// page breaks inside it.
class ParaItem extends BodyItem {
  ParaItem(
    this.text,
    this.pPr,
    this.maxRunPt,
    this.breaks, {
    this.inTextBox = false,
    this.hasDrawing = false,
    this.drawingPt = 0,
    this.drawingWidthPt = 0,
    this.inToc = false,
  });

  /// Part of a table of contents (a TOC field's displayed result). Word
  /// records no page marks there, so its pages are estimated.
  final bool inToc;

  final String text;

  /// Holds a picture, chart or shape: content on the page even without text.
  final bool hasDrawing;

  /// The tallest in-line picture in the paragraph, in points. In-line
  /// pictures sit on a line like characters.
  final double drawingPt;

  /// Total width of the in-line pictures, in points.
  final double drawingWidthPt;

  /// The paragraph's `w:pPr`, or null.
  final XmlElement? pPr;

  /// Largest run font size in points, or null if no run sets one.
  final double? maxRunPt;
  final List<BreakMark> breaks;

  /// From a text box anchored in the paragraph before it.
  final bool inTextBox;

  String? get styleId => _val(_child(pPr, 'pStyle'));

  /// Section properties ending a section after this paragraph.
  XmlElement? get sectPr => _child(pPr, 'sectPr');
}

/// A table cell: its paragraphs and nested tables, in order.
class CellItem {
  CellItem(this.content, this.widthTwips, this.span, this.vMerge);
  final List<BodyItem> content;
  final int? widthTwips;
  final int span;

  /// `restart`, `continue`, or null when the cell isn't vertically merged.
  final String? vMerge;
}

class RowItem {
  RowItem(this.cells, {this.heightTwips, this.exactHeight = false});

  /// `w:trHeight`: the row's minimum height (exact when [exactHeight]).
  final int? heightTwips;
  final bool exactHeight;
  final List<CellItem> cells;

  /// A break before any text in the row: the row starts a new page. True
  /// for explicit, false for rendered (explicit wins), null for none.
  bool? get breakAtStart => _classify().$1;

  /// A break after text in the row: Word split the row over a page, or a
  /// cell ends with a page break. The row stays whole and a new page starts
  /// after it. Same values as [breakAtStart].
  bool? get breakInside => _classify().$2;

  /// Word marks a page boundary in every cell: mid-text in one cell and at
  /// the start of the others. So each break is judged against the whole row:
  /// at the row's start, inside a cell's text, or a companion mark at a
  /// cell's start (after text in an earlier cell), which repeats one of the
  /// other two and only counts when neither exists.
  (bool?, bool?) _classify() {
    bool? start, inside, companion;
    bool? merge(bool? seen, bool explicit) => (seen ?? false) || explicit;
    var rowText = false;
    for (final c in cells) {
      var cellText = false;
      for (final item in c.content) {
        if (item is! ParaItem) {
          cellText = rowText = true;
          continue;
        }
        for (final b in item.breaks) {
          final before = item.text.substring(0, b.offset).trim().isNotEmpty;
          final explicit = !b.rendered;
          if (cellText || before) {
            inside = merge(inside, explicit);
          } else if (rowText) {
            companion = merge(companion, explicit);
          } else {
            start = merge(start, explicit);
          }
        }
        if (item.text.trim().isNotEmpty) cellText = rowText = true;
      }
    }
    if (start == null && inside == null) inside = companion;
    return (start, inside);
  }
}

class TableItem extends BodyItem {
  TableItem(this.rows, this.gridTwips);
  final List<RowItem> rows;

  /// Column widths from `w:tblGrid`.
  final List<int> gridTwips;
}

/// The body's final `w:sectPr` (the last section's settings).
class FinalSection extends BodyItem {
  FinalSection(this.sectPr);
  final XmlElement sectPr;
}

/// Things counted but not read (plan 4.3, spec Q2).
class BodyCounts {
  int footnotes = 0;
  int endnotes = 0;
  int comments = 0;
  int equations = 0;
  int images = 0;
  int renderedBreaks = 0;
}

/// Reads `word/document.xml` as a stream of XML events and yields its
/// content in document order. Text boxes come right after the paragraph
/// they are anchored in. [counts] is filled in as the body is read.
Iterable<BodyItem> readBody(String xml, BodyCounts counts) sync* {
  final r = _Reader(counts);
  for (final e in parseEvents(xml, withNamespace: true)) {
    r.handle(e);
    if (r.out.isNotEmpty) {
      yield* r.out;
      r.out.clear();
    }
  }
}

/// A paragraph being built.
class _Para {
  final StringBuffer text = StringBuffer();
  final List<BreakMark> breaks = [];
  XmlElement? pPr;
  double? maxRunPt;
  bool hasDrawing = false;
  double drawingPt = 0;
  double drawingWidthPt = 0;
  bool inToc = false;

  /// Text-box paragraphs anchored here, sent after this paragraph.
  final List<ParaItem> boxes = [];
}

class _Table {
  final List<RowItem> rows = [];
  final List<int> grid = [];
  List<CellItem>? row;
  int? rowHeight;
  bool rowExact = false;
}

class _Cell {
  final List<BodyItem> content = [];
  int? width;
  int span = 1;
  String? vMerge;
}

/// Field state: in the code part or the displayed result.
/// An open complex field: in its code part or its displayed result.
class _Field {
  bool inCode = true;
  final StringBuffer code = StringBuffer();
  bool get isToc => code.toString().trimLeft().toUpperCase().startsWith('TOC');
}

class _Reader {
  _Reader(this.counts);

  final BodyCounts counts;
  final List<BodyItem> out = [];

  final List<_Para> _paras = [];
  final List<_Table> _tables = [];
  final List<_Cell> _cells = [];

  /// Nesting of `w:txbxContent`; text-box paragraphs go to the anchor.
  int _textBox = 0;

  /// Depth of a subtree being skipped (deleted text, mc:Fallback, math).
  int _skip = 0;
  final List<_Field> _fields = [];

  /// True between the start and end of a `w:instrText` (field code text).
  bool _instr = false;

  /// Inside an in-line (not floating) picture.
  bool _inline = false;

  // Run state.
  bool _runHidden = false;
  double? _runPt;

  // Capturing a properties subtree (pPr, rPr, sectPr, tcPr, tblGrid).
  List<XmlEvent>? _capture;
  int _captureDepth = 0;
  String _captureName = '';

  bool get _inCodeField => _fields.any((f) => f.inCode);

  /// Inside a table of contents: Word records no page marks there.
  bool get _inToc => _fields.any((f) => f.isToc);

  void handle(XmlEvent e) {
    if (_capture != null) {
      _capture!.add(e);
      if (e is XmlStartElementEvent && !e.isSelfClosing) _captureDepth++;
      if (e is XmlEndElementEvent) {
        _captureDepth--;
        if (_captureDepth == 0) _endCapture();
      }
      return;
    }
    if (_skip > 0) {
      if (e is XmlStartElementEvent && !e.isSelfClosing) _skip++;
      if (e is XmlEndElementEvent) _skip--;
      return;
    }
    switch (e) {
      case XmlStartElementEvent():
        _start(e);
        if (e.isSelfClosing) _end(e.namespaceUri, e.localName);
      case XmlEndElementEvent():
        _end(e.namespaceUri, e.localName);
      case XmlTextEvent():
        // Only text inside w:t is content; the rest is formatting whitespace.
        if (_textTarget) _write(e.value);
        if (_instr && _fields.isNotEmpty) _fields.last.code.write(e.value);
      case XmlCDATAEvent():
        if (_textTarget) _write(e.value);
      default:
        break;
    }
  }

  void _start(XmlStartElementEvent e) {
    final ns = e.namespaceUri;
    final name = e.localName;
    if (ns == _mc && name == 'Fallback') return _skipSubtree(e);
    if (ns == _m && (name == 'oMath' || name == 'oMathPara')) {
      counts.equations++;
      return _skipSubtree(e);
    }
    if (ns == _wp && name == 'inline') _inline = true;
    if (ns == _wp && name == 'anchor') _inline = false;
    if (ns == _wp && name == 'extent' && _inline && _paras.isNotEmpty) {
      // An in-line picture's height (EMU, 12,700 per point) takes space in
      // the text; floating pictures have text wrapped around them.
      final cx = int.tryParse(_attrOf(e, 'cx') ?? '');
      final cy = int.tryParse(_attrOf(e, 'cy') ?? '');
      final p = _paras.last;
      if (cy != null && cy / 12700 > p.drawingPt) p.drawingPt = cy / 12700;
      if (cx != null) p.drawingWidthPt += cx / 12700;
    }
    if (ns != _w) return;
    switch (name) {
      case 'del' || 'moveFrom':
        _skipSubtree(e);
      case 'p':
        _paras.add(_Para());
      case 'pPr' || 'rPr' || 'sectPr' || 'tcPr' || 'tblGrid' || 'trPr':
        _startCapture(e);
      case 'r':
        _runHidden = false;
        _runPt = null;
      case 't':
        if (!e.isSelfClosing) _textTarget = true;
      case 'tab' || 'cr':
        _write(' ');
      case 'br':
        final type = _attrOf(e, 'type');
        if (type == 'page') {
          _breakHere(rendered: false);
        } else {
          _write(' ');
        }
      case 'lastRenderedPageBreak':
        counts.renderedBreaks++;
        _breakHere(rendered: true);
      case 'noBreakHyphen':
        _write('-');
      case 'sym':
        final code = int.tryParse(_attrOf(e, 'char') ?? '', radix: 16);
        // Symbol-font glyphs use the private-use area; they aren't text.
        if (code != null && code < 0xE000) _write(String.fromCharCode(code));
      case 'fldChar':
        switch (_attrOf(e, 'fldCharType')) {
          case 'begin':
            _fields.add(_Field());
          case 'separate':
            if (_fields.isNotEmpty) _fields.last.inCode = false;
          case 'end':
            if (_fields.isNotEmpty) _fields.removeLast();
        }
      case 'instrText':
        if (!e.isSelfClosing) _instr = true;
      case 'delText' || 'delInstrText':
        _skipSubtree(e);
      case 'txbxContent':
        _textBox++;
      case 'tbl':
        _tables.add(_Table());
      case 'tr':
        _tables.lastOrNull?.row = [];
      case 'tc':
        _cells.add(_Cell());
      case 'footnoteReference':
        counts.footnotes++;
      case 'endnoteReference':
        counts.endnotes++;
      case 'commentReference':
        counts.comments++;
      case 'drawing' || 'pict' || 'object':
        counts.images++;
        if (_paras.isNotEmpty) _paras.last.hasDrawing = true;
    }
  }

  /// True between the start and end of a `w:t`.
  bool _textTarget = false;

  void _end(String? ns, String name) {
    if (ns != _w) return;
    switch (name) {
      case 't':
        _textTarget = false;
      case 'instrText':
        _instr = false;
      case 'p':
        _endParagraph();
      case 'txbxContent':
        _textBox--;
      case 'tc':
        final c = _cells.removeLast();
        _tables.lastOrNull?.row?.add(
          CellItem(c.content, c.width, c.span, c.vMerge),
        );
      case 'tr':
        final t = _tables.lastOrNull;
        if (t?.row != null) {
          t!.rows.add(
            RowItem(t.row!, heightTwips: t.rowHeight, exactHeight: t.rowExact),
          );
        }
        t?.rowHeight = null;
        t?.rowExact = false;
        t?.row = null;
      case 'tbl':
        final t = _tables.removeLast();
        _emit(TableItem(t.rows, t.grid));
    }
  }

  void _write(String s) {
    if (_runHidden || _inCodeField || _paras.isEmpty) return;
    if (_inToc) _paras.last.inToc = true;
    _paras.last.text.write(s);
  }

  void _breakHere({required bool rendered}) {
    if (_paras.isEmpty || _textBox > 0) return;
    final p = _paras.last;
    p.breaks.add(BreakMark(p.text.length, rendered: rendered));
  }

  void _endParagraph() {
    final p = _paras.removeLast();
    final item = ParaItem(
      p.text.toString(),
      p.pPr,
      p.maxRunPt,
      p.breaks,
      inTextBox: _textBox > 0,
      hasDrawing: p.hasDrawing,
      drawingPt: p.drawingPt,
      drawingWidthPt: p.drawingWidthPt,
      inToc: p.inToc,
    );
    if (_textBox > 0 && _paras.isNotEmpty) {
      // A text-box paragraph: hold it until its anchor paragraph ends.
      _paras.last.boxes
        ..add(item)
        ..addAll(p.boxes);
      return;
    }
    _emit(item);
    for (final b in p.boxes) {
      _emit(b);
    }
  }

  /// Sends [item] to the innermost open cell, or out of the body.
  void _emit(BodyItem item) {
    if (_cells.isNotEmpty) {
      _cells.last.content.add(item);
    } else {
      out.add(item);
    }
  }

  void _skipSubtree(XmlStartElementEvent e) {
    if (!e.isSelfClosing) _skip = 1;
  }

  void _startCapture(XmlStartElementEvent e) {
    _captureName = e.localName;
    _capture = [e];
    _captureDepth = e.isSelfClosing ? 0 : 1;
    if (e.isSelfClosing) _endCapture();
  }

  void _endCapture() {
    final events = _capture!;
    _capture = null;
    final nodes = const XmlNodeDecoder().convert(events);
    final el = nodes.whereType<XmlElement>().firstOrNull;
    if (el == null) return;
    switch (_captureName) {
      case 'pPr':
        if (_paras.isNotEmpty) _paras.last.pPr = el;
      case 'rPr':
        // Run properties; a paragraph mark's rPr sits inside pPr instead.
        // Only `vanish` hides text on the page. `webHidden` hides it in web
        // layout view alone (Word uses it for contents page numbers).
        _runHidden = _on(_child(el, 'vanish'));
        final sz = double.tryParse(_val(_child(el, 'sz')) ?? '');
        _runPt = sz == null ? null : sz / 2;
        if (_runPt != null && _paras.isNotEmpty) {
          final p = _paras.last;
          if (p.maxRunPt == null || _runPt! > p.maxRunPt!) p.maxRunPt = _runPt;
        }
      case 'sectPr':
        // Only the body's own sectPr gets here; a paragraph's is in its pPr.
        if (_paras.isEmpty && _tables.isEmpty) out.add(FinalSection(el));
      case 'tcPr':
        if (_cells.isNotEmpty) {
          final c = _cells.last;
          // Only a width in twips; percentages and "auto" are resolved from
          // the table grid instead.
          final tcW = _child(el, 'tcW');
          final type = _attrEl(tcW, 'type') ?? 'dxa';
          c.width = type == 'dxa'
              ? int.tryParse(_attrEl(tcW, 'w') ?? '')
              : null;
          c.span = int.tryParse(_val(_child(el, 'gridSpan')) ?? '') ?? 1;
          final vm = _child(el, 'vMerge');
          if (vm != null) {
            c.vMerge = _val(vm) == 'restart' ? 'restart' : 'continue';
          }
        }
      case 'trPr':
        final h = _child(el, 'trHeight');
        final t = _tables.lastOrNull;
        if (h != null && t != null) {
          t.rowHeight = int.tryParse(_attrEl(h, 'val') ?? '');
          t.rowExact = _attrEl(h, 'hRule') == 'exact';
        }
      case 'tblGrid':
        final t = _tables.lastOrNull;
        if (t != null) {
          for (final g in el.childElements.where(
            (c) => c.localName == 'gridCol',
          )) {
            t.grid.add(int.tryParse(_attrEl(g, 'w') ?? '') ?? 0);
          }
        }
    }
  }
}

String? _attrOf(XmlStartElementEvent e, String local) {
  for (final a in e.attributes) {
    final n = a.name;
    final l = n.contains(':') ? n.substring(n.indexOf(':') + 1) : n;
    if (l == local) return a.value;
  }
  return null;
}

XmlElement? _child(XmlElement? e, String local) {
  if (e == null) return null;
  for (final c in e.childElements) {
    if (c.localName == local) return c;
  }
  return null;
}

String? _attrEl(XmlElement? e, String local) {
  if (e == null) return null;
  for (final a in e.attributes) {
    if (a.name.local == local) return a.value;
  }
  return null;
}

String? _val(XmlElement? e) => _attrEl(e, 'val');

bool _on(XmlElement? e) {
  if (e == null) return false;
  final v = _val(e);
  return v == null || v == '1' || v == 'true' || v == 'on';
}
