import 'package:xml/xml.dart';

/// Page settings of one section (plan 4.3, D1). Lengths in points.
class SectionProps {
  const SectionProps({
    this.type = 'nextPage',
    this.pageWidthPt = 612,
    this.pageHeightPt = 792,
    this.marginTopPt = 72,
    this.marginBottomPt = 72,
    this.marginLeftPt = 72,
    this.marginRightPt = 72,
    this.gutterPt = 0,
    this.columns = 1,
    this.columnSpacePt = 36,
  });

  /// Word's defaults when a document has no section properties: US Letter,
  /// 1-inch margins.
  static const fallback = SectionProps();

  factory SectionProps.parse(XmlElement? sectPr) {
    if (sectPr == null) return fallback;
    final pgSz = _child(sectPr, 'pgSz');
    final pgMar = _child(sectPr, 'pgMar');
    final cols = _child(sectPr, 'cols');
    double pt(XmlElement? e, String a, double dflt) {
      final v = double.tryParse(_attr(e, a) ?? '');
      return v == null ? dflt : v / 20;
    }

    return SectionProps(
      type: _attr(_child(sectPr, 'type'), 'val') ?? 'nextPage',
      pageWidthPt: pt(pgSz, 'w', 612),
      pageHeightPt: pt(pgSz, 'h', 792),
      // Negative top/bottom margins mean "don't move for headers"; use size.
      marginTopPt: pt(pgMar, 'top', 72).abs(),
      marginBottomPt: pt(pgMar, 'bottom', 72).abs(),
      marginLeftPt: pt(pgMar, 'left', pt(pgMar, 'start', 72)),
      marginRightPt: pt(pgMar, 'right', pt(pgMar, 'end', 72)),
      gutterPt: pt(pgMar, 'gutter', 0),
      columns: int.tryParse(_attr(cols, 'num') ?? '')?.clamp(1, 10) ?? 1,
      columnSpacePt: pt(cols, 'space', 36),
    );
  }

  /// `nextPage`, `oddPage`, `evenPage`, `continuous` or `nextColumn`.
  final String type;
  final double pageWidthPt;
  final double pageHeightPt;
  final double marginTopPt;
  final double marginBottomPt;
  final double marginLeftPt;
  final double marginRightPt;
  final double gutterPt;
  final int columns;
  final double columnSpacePt;

  /// Whether the section after this one's end starts on a new page.
  bool get startsNewPage => type != 'continuous' && type != 'nextColumn';

  /// Width of one text column.
  double get columnWidthPt {
    final text = pageWidthPt - marginLeftPt - marginRightPt - gutterPt;
    final w = (text - (columns - 1) * columnSpacePt) / columns;
    return w < 36 ? 36 : w;
  }

  /// Text height of one page, counting every column (text flows down one
  /// column, then the next).
  double get flowHeightPt {
    final h = pageHeightPt - marginTopPt - marginBottomPt;
    return (h < 72 ? 72.0 : h) * columns;
  }
}

/// Every section's `w:sectPr` in [documentXml], in order, without a full
/// parse: section settings come at the end of each section, but the page
/// estimate needs them before (plan 4.4). Tracked-change copies inside
/// `w:sectPrChange` are skipped.
List<SectionProps> scanSections(String documentXml) {
  final result = <SectionProps>[];
  var i = 0;
  while (true) {
    final start = documentXml.indexOf('<w:sectPr', i);
    if (start < 0) break;
    final after = start + '<w:sectPr'.length;
    // Skip <w:sectPrChange ...>.
    if (after < documentXml.length && documentXml[after] == 'C') {
      i = after;
      continue;
    }
    final end = _elementEnd(documentXml, start);
    if (end < 0) break;
    final text = documentXml.substring(start, end);
    try {
      final el = XmlDocument.parse(
        text.replaceFirst(
          '<w:sectPr',
          '<w:sectPr xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" '
              'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"',
        ),
      ).rootElement;
      // Drop a tracked-change copy nested inside.
      el.childElements
          .where((c) => c.localName == 'sectPrChange')
          .toList()
          .forEach((c) => c.remove());
      result.add(SectionProps.parse(el));
    } on XmlException {
      result.add(SectionProps.fallback);
    }
    i = end;
  }
  return result;
}

/// End offset of the `w:sectPr` element starting at [start], counting
/// nested `w:sectPr` (inside `w:sectPrChange`).
int _elementEnd(String s, int start) {
  final tagEnd = s.indexOf('>', start);
  if (tagEnd < 0) return -1;
  if (s[tagEnd - 1] == '/') return tagEnd + 1;
  var depth = 1;
  var i = tagEnd + 1;
  while (depth > 0) {
    final open = s.indexOf('<w:sectPr', i);
    final close = s.indexOf('</w:sectPr>', i);
    if (close < 0) return -1;
    if (open >= 0 && open < close) {
      final next = open + '<w:sectPr'.length;
      if (s[next] != 'C') {
        final e = s.indexOf('>', open);
        if (e > 0 && s[e - 1] != '/') depth++;
      }
      i = next;
    } else {
      depth--;
      i = close + '</w:sectPr>'.length;
    }
  }
  return i;
}

XmlElement? _child(XmlElement? e, String local) {
  if (e == null) return null;
  for (final c in e.childElements) {
    if (c.localName == local) return c;
  }
  return null;
}

String? _attr(XmlElement? e, String local) {
  if (e == null) return null;
  for (final a in e.attributes) {
    if (a.name.local == local) return a.value;
  }
  return null;
}
