// Numbers written in digits, said as words, for the natural voices that
// can't read digits (ST-29 D2: the RASA voices skip them). The words come
// from CLDR's number spelling rules (number_rules.dart).
//
// Only the parts of the rule format these languages use are read: base
// values, ">>", "<<", "=%set=", rule set names inside them, "[optional]"
// and "[if more|if none]".
import 'number_rules.dart';

/// The ten digits of each script the RASA languages use, with ASCII.
const _zeros = [
  0x30, // ASCII
  0x0966, // Devanagari (Marathi)
  0x09E6, // Bengali
  0x0A66, // Gurmukhi (Punjabi)
  0x0BE6, // Tamil
  0x0C66, // Telugu
  0x0CE6, // Kannada
  0x0D66, // Malayalam
];

/// The value of a digit of any of these scripts, or null.
int? digitValue(int codeUnit) {
  for (final z in _zeros) {
    if (codeUnit >= z && codeUnit <= z + 9) return codeUnit - z;
  }
  return null;
}

final _digit = '[${_zeros.map((z) {
  String c(int u) => String.fromCharCode(u);
  return '${c(z)}-${c(z + 9)}';
}).join()}]';

/// A number in digits: "42", "1,947", "1,00,000", "3.5".
final _number = RegExp('$_digit+(?:,$_digit+)*(?:\\.$_digit+)?');

/// Longer whole numbers are said digit by digit (phone numbers, codes).
const _longest = 9;

final _spellers = <String, NumberSpeller?>{};

/// [text] with each number in digits said in [language]'s words; as it is
/// for a language without rules.
String spellNumbers(String text, String language) {
  final s = _spellers.putIfAbsent(language, () {
    final rules = numberRules[language];
    return rules == null ? null : NumberSpeller(rules);
  });
  if (s == null) return text;
  return text.replaceAllMapped(_number, (m) => s.digits(m[0]!));
}

/// Says numbers with one language's rules.
class NumberSpeller {
  NumberSpeller(String rules) : _sets = _parse(rules) {
    for (final set in _sets.values) {
      final point = set.special['x.x'];
      if (point != null) {
        // "<< புள்ளி >>": the word between the two parts.
        _point = point.replaceAll(RegExp('[<>]+'), '').trim();
        break;
      }
    }
  }

  final Map<String, _RuleSet> _sets;
  String? _point;

  /// The words for [n] (0 or more).
  String whole(int n) => _format(n, '%spellout-numbering');

  /// The words for a number in digits, as written: grouping commas left
  /// out, a decimal part said digit by digit.
  String digits(String written) {
    final parts = written.replaceAll(',', '').split('.');
    String plain(String d) =>
        String.fromCharCodes(d.codeUnits.map((u) => 0x30 + digitValue(u)!));
    String oneByOne(String d) =>
        plain(d).split('').map((c) => whole(int.parse(c))).join(' ');
    final w = plain(parts[0]);
    final out = <String>[
      if (w.length > _longest || (w.length > 1 && w.startsWith('0')))
        oneByOne(w)
      else
        whole(int.parse(w)),
    ];
    if (parts.length > 1) {
      final point = _point;
      if (point == null) return written;
      out
        ..add(point)
        ..add(oneByOne(parts[1]));
    }
    return out.join(' ');
  }

  String _format(int n, String setName) {
    final set = _sets[setName];
    if (set == null) throw StateError('no rule set $setName');
    _Rule? rule;
    for (final r in set.rules) {
      if (r.base <= n) {
        rule = r;
      } else {
        break;
      }
    }
    if (rule == null) throw StateError('no rule for $n in $setName');
    return _render(rule.body, n, rule.divisor, setName);
  }

  String _render(String body, int n, int divisor, String setName) {
    final out = StringBuffer();
    var i = 0;
    while (i < body.length) {
      final c = body[i];
      if (c == '[') {
        final end = body.indexOf(']', i);
        final inner = body.substring(i + 1, end);
        final bar = inner.indexOf('|');
        final more = n % divisor != 0;
        final part = bar < 0
            ? (more ? inner : '')
            : (more ? inner.substring(0, bar) : inner.substring(bar + 1));
        out.write(_render(part, n, divisor, setName));
        i = end + 1;
      } else if (c == '>' || c == '<' || c == '=') {
        final end = body.indexOf(c, i + 1);
        final name = body.substring(i + 1, end);
        final target = name.isEmpty ? setName : name;
        if (name.isNotEmpty && !name.startsWith('%')) {
          throw StateError('unsupported substitution $c$name$c');
        }
        final value = switch (c) {
          '>' => n % divisor,
          '<' => n ~/ divisor,
          _ => n,
        };
        out.write(_format(value, target));
        i = end + 1;
      } else {
        out.write(c);
        i++;
      }
    }
    return out.toString();
  }

  static Map<String, _RuleSet> _parse(String rules) {
    final sets = <String, _RuleSet>{};
    _RuleSet? set;
    for (var line in rules.split('\n')) {
      line = line.trim();
      if (line.isEmpty) continue;
      if (line.endsWith(':') && line.startsWith('%')) {
        set = sets[line.substring(0, line.length - 1)] = _RuleSet();
        continue;
      }
      final colon = line.indexOf(':');
      final key = line.substring(0, colon).trim();
      var body = line.substring(colon + 1).trim();
      if (body.endsWith(';')) body = body.substring(0, body.length - 1);
      // A leading apostrophe keeps the spaces after it.
      if (body.startsWith("'")) body = body.substring(1);
      final base = int.tryParse(key);
      if (base == null) {
        set!.special[key] = body;
      } else {
        set!.rules.add(_Rule(base, body));
      }
    }
    return sets;
  }
}

class _RuleSet {
  final rules = <_Rule>[];
  final special = <String, String>{};
}

class _Rule {
  _Rule(this.base, this.body) : divisor = _divisor(base);
  final int base;
  final String body;
  final int divisor;

  /// The largest power of 10 not above [base].
  static int _divisor(int base) {
    var d = 1;
    while (d * 10 <= base) {
      d *= 10;
    }
    return d;
  }
}
