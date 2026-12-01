import 'package:meta/meta.dart';
import 'package:xml/xml.dart';

/// The WordprocessingML namespace (transitional).
const wordNs = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';

/// Paragraph and run properties that matter for extraction and page
/// estimates (plan 4.2). Sizes in points, spacing in twips (1/20 pt).
@immutable
class ParaStyle {
  const ParaStyle({
    this.fontSizePt = 11,
    this.bold = false,
    this.spaceBefore = 0,
    this.spaceAfter = 0,
    this.lineTwips = 240,
    this.lineRule = 'auto',
    this.keepNext = false,
    this.pageBreakBefore = false,
    this.outlineLevel,
    this.isTitle = false,
    this.numId,
    this.ilvl = 0,
    this.indentLeft = 0,
    this.indentRight = 0,
  });

  final double fontSizePt;
  final bool bold;
  final int spaceBefore;
  final int spaceAfter;

  /// `w:spacing w:line`: with rule `auto`, 240 = single spacing.
  final int lineTwips;
  final String lineRule;
  final bool keepNext;
  final bool pageBreakBefore;

  /// 0 to 8 for Heading 1 to 9; null for body text.
  final int? outlineLevel;
  final bool isTitle;
  final int? numId;
  final int ilvl;
  final int indentLeft;
  final int indentRight;

  /// Heading level for the map's side record: 0 for Title, 1 to 9 for
  /// Heading 1 to 9, null when not a heading.
  int? get headingLevel => isTitle
      ? 0
      : (outlineLevel != null && outlineLevel! <= 8 ? outlineLevel! + 1 : null);

  /// Height of one line in points.
  double get lineHeightPt => switch (lineRule) {
    'exact' || 'atLeast' => lineTwips / 20,
    _ => fontSizePt * 1.17 * (lineTwips / 240),
  };

  ParaStyle _merge(_Props p) => ParaStyle(
    fontSizePt: p.fontSizePt ?? fontSizePt,
    bold: p.bold ?? bold,
    spaceBefore: p.spaceBefore ?? spaceBefore,
    spaceAfter: p.spaceAfter ?? spaceAfter,
    lineTwips: p.lineTwips ?? lineTwips,
    lineRule: p.lineRule ?? lineRule,
    keepNext: p.keepNext ?? keepNext,
    pageBreakBefore: p.pageBreakBefore ?? pageBreakBefore,
    outlineLevel: p.outlineLevelSet ? p.outlineLevel : outlineLevel,
    isTitle: p.isTitle ?? isTitle,
    numId: p.numId ?? numId,
    ilvl: p.ilvl ?? ilvl,
    indentLeft: p.indentLeft ?? indentLeft,
    indentRight: p.indentRight ?? indentRight,
  );
}

/// Properties set directly in one `w:pPr` / `w:rPr` (null = not set).
class _Props {
  double? fontSizePt;
  bool? bold;
  int? spaceBefore;
  int? spaceAfter;
  int? lineTwips;
  String? lineRule;
  bool? keepNext;
  bool? pageBreakBefore;
  int? outlineLevel;
  bool outlineLevelSet = false;
  bool? isTitle;
  int? numId;
  int? ilvl;
  int? indentLeft;
  int? indentRight;
}

class _StyleDef {
  _StyleDef(this.id, this.name, this.basedOn, this.props);
  final String id;
  final String name;
  final String? basedOn;
  final _Props props;
}

/// Word's styles, resolved through `basedOn` (plan 4.2).
class StyleSheet {
  StyleSheet._(this._defaults, this._defs, this._defaultParaId);

  /// Styles from the text of `word/styles.xml`, or Word's defaults when the
  /// part is missing.
  factory StyleSheet.parse(String? stylesXml) {
    if (stylesXml == null) return StyleSheet._(const ParaStyle(), {}, null);
    final doc = XmlDocument.parse(stylesXml);
    final root = doc.rootElement;
    var defaults = const ParaStyle();
    final docDefaults = _child(root, 'docDefaults');
    if (docDefaults != null) {
      final rPr = _child(_child(docDefaults, 'rPrDefault'), 'rPr');
      final pPr = _child(_child(docDefaults, 'pPrDefault'), 'pPr');
      final p = _Props();
      _readParaProps(pPr, p);
      _readRunProps(rPr, p);
      defaults = defaults._merge(p);
    }
    final defs = <String, _StyleDef>{};
    String? defaultPara;
    for (final s in root.childElements.where((e) => _is(e, 'style'))) {
      if (_attr(s, 'type') != 'paragraph') continue;
      final id = _attr(s, 'styleId');
      if (id == null) continue;
      final name = (_val(_child(s, 'name')) ?? id).toLowerCase();
      final p = _Props();
      _readParaProps(_child(s, 'pPr'), p);
      _readRunProps(_child(s, 'rPr'), p);
      final heading = RegExp(r'^heading ([1-9])$').firstMatch(name);
      if (heading != null && !p.outlineLevelSet) {
        p
          ..outlineLevel = int.parse(heading.group(1)!) - 1
          ..outlineLevelSet = true;
      }
      if (name == 'title') p.isTitle = true;
      defs[id] = _StyleDef(id, name, _val(_child(s, 'basedOn')), p);
      if (_attr(s, 'default') == '1' || _attr(s, 'default') == 'true') {
        defaultPara = id;
      }
    }
    return StyleSheet._(defaults, defs, defaultPara);
  }

  final ParaStyle _defaults;
  final Map<String, _StyleDef> _defs;
  final String? _defaultParaId;
  final Map<String, ParaStyle> _cache = {};

  /// The resolved style for paragraph style [id] (the default paragraph
  /// style when null or unknown).
  ParaStyle style(String? id) {
    final key = (id != null && _defs.containsKey(id)) ? id : _defaultParaId;
    if (key == null) return _defaults;
    return _cache[key] ??= _resolve(key, 0);
  }

  /// [style] with a paragraph's direct `w:pPr` and its runs' sizes applied.
  ParaStyle forParagraph(String? styleId, XmlElement? pPr) {
    final base = style(styleId);
    if (pPr == null) return base;
    final p = _Props();
    _readParaProps(pPr, p);
    _readRunProps(_child(pPr, 'rPr'), p);
    return base._merge(p);
  }

  ParaStyle _resolve(String id, int depth) {
    final def = _defs[id]!;
    final parentId = def.basedOn;
    final parent =
        (parentId != null && _defs.containsKey(parentId) && depth < 20)
        ? _resolve(parentId, depth + 1)
        : _defaults;
    // Title and heading-ness come from the style itself, not its parents:
    // a style based on Title is not a title.
    final inherited = ParaStyle(
      fontSizePt: parent.fontSizePt,
      bold: parent.bold,
      spaceBefore: parent.spaceBefore,
      spaceAfter: parent.spaceAfter,
      lineTwips: parent.lineTwips,
      lineRule: parent.lineRule,
      keepNext: parent.keepNext,
      pageBreakBefore: parent.pageBreakBefore,
      outlineLevel: parent.outlineLevel,
      numId: parent.numId,
      ilvl: parent.ilvl,
      indentLeft: parent.indentLeft,
      indentRight: parent.indentRight,
    );
    return inherited._merge(def.props);
  }
}

/// Reads `w:pPr` children into [p].
void _readParaProps(XmlElement? pPr, _Props p) {
  if (pPr == null) return;
  for (final e in pPr.childElements) {
    switch (e.localName) {
      case 'spacing':
        p.spaceBefore = _int(_attr(e, 'before')) ?? p.spaceBefore;
        p.spaceAfter = _int(_attr(e, 'after')) ?? p.spaceAfter;
        p.lineTwips = _int(_attr(e, 'line')) ?? p.lineTwips;
        p.lineRule = _attr(e, 'lineRule') ?? p.lineRule;
      case 'keepNext':
        p.keepNext = _on(e);
      case 'pageBreakBefore':
        p.pageBreakBefore = _on(e);
      case 'outlineLvl':
        final v = _int(_val(e));
        p
          ..outlineLevel = (v != null && v <= 8) ? v : null
          ..outlineLevelSet = true;
      case 'numPr':
        p.numId = _int(_val(_child(e, 'numId')));
        p.ilvl = _int(_val(_child(e, 'ilvl'))) ?? 0;
      case 'ind':
        p.indentLeft =
            _int(_attr(e, 'left') ?? _attr(e, 'start')) ?? p.indentLeft;
        p.indentRight =
            _int(_attr(e, 'right') ?? _attr(e, 'end')) ?? p.indentRight;
    }
  }
}

/// Reads `w:rPr` children into [p] (size and bold only).
void _readRunProps(XmlElement? rPr, _Props p) {
  if (rPr == null) return;
  for (final e in rPr.childElements) {
    switch (e.localName) {
      case 'sz':
        final v = _int(_val(e));
        if (v != null) p.fontSizePt = v / 2;
      case 'b':
        p.bold = _on(e);
    }
  }
}

bool _is(XmlElement e, String local) => e.localName == local;

XmlElement? _child(XmlElement? e, String local) {
  if (e == null) return null;
  for (final c in e.childElements) {
    if (c.localName == local) return c;
  }
  return null;
}

/// A `w:` attribute by local name (prefix-agnostic).
String? _attr(XmlElement e, String local) {
  for (final a in e.attributes) {
    if (a.name.local == local) return a.value;
  }
  return null;
}

String? _val(XmlElement? e) => e == null ? null : _attr(e, 'val');

int? _int(String? s) => s == null ? null : int.tryParse(s);

/// An on/off property: present with no value, or a true value.
bool _on(XmlElement e) {
  final v = _val(e);
  return v == null || v == '1' || v == 'true' || v == 'on';
}

/// Parses a single `w:pPr` element (for tests and the body reader).
XmlElement parsePPr(String xml) => XmlDocument.parse(xml).rootElement;
