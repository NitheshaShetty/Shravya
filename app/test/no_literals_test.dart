// Screens use tokens and the string file only (spec 4.3, 4.6; task G3):
// no colour values, font names or English sentences outside lib/src/theme/.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _colour = RegExp(
  r'Color\(0x|(?<![A-Za-z])Colors\.(?!transparent\b)|#[0-9A-Fa-f]{6}\b',
);
final _font = RegExp(
  r"""['"](Manrope|Inter|NotoSansDevanagari|Noto Sans Devanagari)['"]""",
);

/// A quoted string of two or more words of letters, like 'Coming soon'.
final _sentence = RegExp(
  r"'[A-Z][a-z]+(?: [A-Za-z,.]+)+'"
  '|'
  r'"[A-Z][a-z]+(?: [A-Za-z,.]+)+"',
);

/// Problems in one file's source, as "line: text".
List<String> findLiterals(String source) {
  final problems = <String>[];
  final lines = source.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final code = line.trimLeft();
    if (code.startsWith('//') || code.startsWith('import ')) continue;
    if (_colour.hasMatch(line) ||
        _font.hasMatch(line) ||
        _sentence.hasMatch(line)) {
      problems.add('${i + 1}: ${code.trim()}');
    }
  }
  return problems;
}

void main() {
  test('the check itself finds literals', () {
    expect(findLiterals("color: Color(0xFF123456),"), hasLength(1));
    expect(findLiterals("color: Colors.red,"), hasLength(1));
    expect(findLiterals("fontFamily: 'Manrope',"), hasLength(1));
    expect(findLiterals("Text('Coming soon'),"), hasLength(1));
    expect(findLiterals("color: Colors.transparent,"), isEmpty);
    expect(findLiterals("const light = ShravyaColors.light;"), isEmpty);
    expect(findLiterals("Text(l10n.homeCardLine),"), isEmpty);
    expect(findLiterals("// Text('Coming soon')"), isEmpty);
  });

  test('no literals in screens', () {
    final files = Directory('lib/src')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => !f.uri.pathSegments.contains('theme'));
    expect(files, isNotEmpty);
    final problems = <String>[];
    for (final f in files) {
      for (final p in findLiterals(f.readAsStringSync())) {
        problems.add('${f.path}:$p');
      }
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}
