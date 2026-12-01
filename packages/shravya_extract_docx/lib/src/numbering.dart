import 'package:xml/xml.dart';

/// One list level: number format, level text and start value.
class _Level {
  _Level(this.format, this.text, this.start);
  final String format;
  final String text;
  final int start;
}

/// Word list numbering (`word/numbering.xml`), turned into the text Word
/// shows before each item, such as "3." or "2.1." (spec Q3, plan 4.2).
///
/// Call [label] once per list paragraph, in document order: counters
/// advance as Word's do. Lists that share an abstract definition continue
/// one count unless a start override restarts it.
class Numbering {
  Numbering._(this._abstract, this._numToAbstract, this._overrides);

  factory Numbering.parse(String? xml) {
    if (xml == null) return Numbering._({}, {}, {});
    final root = XmlDocument.parse(xml).rootElement;
    final abstract = <int, Map<int, _Level>>{};
    final numToAbstract = <int, int>{};
    final overrides = <int, Map<int, int>>{};
    for (final e in root.childElements) {
      if (e.localName == 'abstractNum') {
        final id = int.tryParse(_attr(e, 'abstractNumId') ?? '');
        if (id == null) continue;
        abstract[id] = {
          for (final l in e.childElements.where((c) => c.localName == 'lvl'))
            int.tryParse(_attr(l, 'ilvl') ?? '') ?? 0: _readLevel(l),
        };
      } else if (e.localName == 'num') {
        final id = int.tryParse(_attr(e, 'numId') ?? '');
        final abs = int.tryParse(_val(_child(e, 'abstractNumId')) ?? '');
        if (id == null || abs == null) continue;
        numToAbstract[id] = abs;
        for (final o in e.childElements.where(
          (c) => c.localName == 'lvlOverride',
        )) {
          final lvl = int.tryParse(_attr(o, 'ilvl') ?? '') ?? 0;
          final start = int.tryParse(_val(_child(o, 'startOverride')) ?? '');
          if (start != null) (overrides[id] ??= {})[lvl] = start;
        }
      }
    }
    return Numbering._(abstract, numToAbstract, overrides);
  }

  final Map<int, Map<int, _Level>> _abstract;
  final Map<int, int> _numToAbstract;
  final Map<int, Map<int, int>> _overrides;

  /// Counters per abstract list, per level. Word continues one count across
  /// every numId that shares an abstract list, unless a numId restarts it
  /// with a start override.
  final Map<int, List<int?>> _counters = {};

  /// (numId, level) pairs whose start override has been applied.
  final Set<(int, int)> _restarted = {};

  /// Whether [numId] is a real list (numId 0 means "no list" in Word).
  bool isList(int? numId) =>
      numId != null && numId != 0 && _numToAbstract.containsKey(numId);

  /// The number text for the next item of list [numId] at level [ilvl], or
  /// '' for bullets and formats we don't render.
  String label(int numId, int ilvl) {
    final abs = _numToAbstract[numId];
    final levels = _abstract[abs];
    if (abs == null || levels == null) return '';
    final counters = _counters[abs] ??= List<int?>.filled(9, null);
    final lvl = ilvl.clamp(0, 8);
    final override = _overrides[numId]?[lvl];
    if (override != null && _restarted.add((numId, lvl))) {
      counters[lvl] = override;
    } else {
      final start = levels[lvl]?.start ?? 1;
      counters[lvl] = counters[lvl] == null ? start : counters[lvl]! + 1;
    }
    // A higher-level item restarts the levels below it.
    for (var i = lvl + 1; i < 9; i++) {
      counters[i] = null;
    }
    final level = levels[lvl];
    if (level == null || level.format == 'bullet' || level.format == 'none') {
      return '';
    }
    var unknown = false;
    final text = level.text.replaceAllMapped(RegExp(r'%([1-9])'), (m) {
      final i = int.parse(m.group(1)!) - 1;
      final fmt = levels[i]?.format ?? 'decimal';
      final n = counters[i] ?? levels[i]?.start ?? 1;
      final s = formatNumber(n, fmt);
      if (s == null) unknown = true;
      return s ?? '';
    });
    return unknown ? '' : text.trim();
  }
}

_Level _readLevel(XmlElement l) => _Level(
  _val(_child(l, 'numFmt')) ?? 'decimal',
  _val(_child(l, 'lvlText')) ?? '',
  int.tryParse(_val(_child(l, 'start')) ?? '') ?? 1,
);

/// [n] in Word number format [format], or null for formats not rendered.
String? formatNumber(int n, String format) => switch (format) {
  'decimal' => '$n',
  'decimalZero' => n < 10 ? '0$n' : '$n',
  'lowerLetter' => _letters(n),
  'upperLetter' => _letters(n).toUpperCase(),
  'lowerRoman' => _roman(n).toLowerCase(),
  'upperRoman' => _roman(n),
  _ => null,
};

/// Word's letter numbering: a..z, then aa..zz, then aaa...
String _letters(int n) {
  if (n < 1) return '';
  final letter = String.fromCharCode(0x61 + (n - 1) % 26);
  return letter * ((n - 1) ~/ 26 + 1);
}

String _roman(int n) {
  if (n < 1 || n > 3999) return '$n';
  const vals = [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1];
  const syms = [
    'M',
    'CM',
    'D',
    'CD',
    'C',
    'XC',
    'L',
    'XL',
    'X',
    'IX',
    'V',
    'IV',
    'I',
  ];
  final b = StringBuffer();
  var r = n;
  for (var i = 0; i < vals.length; i++) {
    while (r >= vals[i]) {
      b.write(syms[i]);
      r -= vals[i];
    }
  }
  return b.toString();
}

XmlElement? _child(XmlElement? e, String local) {
  if (e == null) return null;
  for (final c in e.childElements) {
    if (c.localName == local) return c;
  }
  return null;
}

String? _attr(XmlElement e, String local) {
  for (final a in e.attributes) {
    if (a.name.local == local) return a.value;
  }
  return null;
}

String? _val(XmlElement? e) => e == null ? null : _attr(e, 'val');
