// Cleanup scoring for the PDF corpus report (ST-06 spec 6, task E3): the
// roles and joined words on each checked page against
// corpus/cleanup/pdf/<file>.json.
import 'dart:convert';
import 'dart:io';

import 'package:shravya_contracts/shravya_contracts.dart';

/// One checked page's expected cleanup.
typedef ExpectedCleanup = ({
  int page,
  List<({String text, String role})> flagged,
  List<String> hyphens,
});

/// The expected pages from [path], or null when there is no file.
List<ExpectedCleanup>? readExpectedCleanup(String path) {
  final f = File(path);
  if (!f.existsSync()) return null;
  final j = jsonDecode(f.readAsStringSync()) as Map;
  return [
    for (final p in (j['pages'] as List).cast<Map>())
      (
        page: p['page'] as int,
        flagged: [
          for (final x in (p['flagged'] as List).cast<Map>())
            (text: x['text'] as String, role: x['role'] as String),
        ],
        hyphens: (p['hyphens'] as List).cast<String>(),
      ),
  ];
}

String _key(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '');

bool _sameText(String a, String b) {
  final x = _key(a), y = _key(b);
  return x.isNotEmpty && (x == y || x.contains(y) || y.contains(x));
}

const _cleanupRoles = {
  BlockRole.header,
  BlockRole.footer,
  BlockRole.pageNumber,
};

/// Totals over many pages.
class CleanupReport {
  int expected = 0, found = 0, flagged = 0, correct = 0;
  int bodyWords = 0, wrongWords = 0;
  int hyphens = 0, joined = 0;
  final List<String> notes = [];

  /// Scores one page: [blocks] are our blocks on that page.
  void add(String file, ExpectedCleanup e, List<Block> blocks) {
    final ours = blocks.where((b) => _cleanupRoles.contains(b.role)).toList();
    final used = <Block>{};
    for (final x in e.flagged) {
      expected++;
      final hit = ours.where(
        (b) =>
            !used.contains(b) &&
            b.role.name == x.role &&
            _sameText(b.text, x.text),
      );
      if (hit.isNotEmpty) {
        found++;
        used.add(hit.first);
      } else {
        notes.add('- $file p${e.page}: ${x.role} not found: "${x.text}"');
      }
    }
    flagged += ours.length;
    correct += used.length;
    for (final b in blocks) {
      final words = b.text.split(RegExp(r'\s+')).length;
      if (_cleanupRoles.contains(b.role) && !used.contains(b)) {
        wrongWords += words;
        notes.add(
          '- $file p${e.page}: flagged, not expected (${b.role.name}): '
          '"${b.text.length > 60 ? b.text.substring(0, 60) : b.text}"',
        );
      } else if (!_cleanupRoles.contains(b.role)) {
        bodyWords += words;
      }
    }
    // Joined words: each expected word must be a whole word in our text.
    final tokens = {
      for (final t
          in blocks
              .map((b) => b.text)
              .join(' ')
              .split(RegExp(r'[^\p{L}\p{N}-]+', unicode: true)))
        t,
    };
    for (final w in e.hyphens) {
      hyphens++;
      if (tokens.contains(w)) {
        joined++;
      } else {
        notes.add('- $file p${e.page}: hyphen not joined as "$w"');
      }
    }
  }

  String markdown() {
    String pct(int a, int b) =>
        b == 0 ? '-' : '${(100 * a / b).toStringAsFixed(1)}%';
    String verdict(bool ok, int b) =>
        b == 0 ? 'no data' : (ok ? 'PASS' : 'FAIL');
    final body = bodyWords + wrongWords;
    final out = StringBuffer()
      ..writeln('## Cleanup (ST-06)')
      ..writeln()
      ..writeln('| Measure | Result | Threshold | Verdict |')
      ..writeln('|---|---|---|---|')
      ..writeln(
        '| Headers, footers and page numbers found (recall) | '
        '${pct(found, expected)} ($found of $expected) | ≥ 90% | '
        '${verdict(found >= 0.9 * expected, expected)} |',
      )
      ..writeln(
        '| Flagged blocks that are expected (precision) | '
        '${pct(correct, flagged)} ($correct of $flagged) | ≥ 98% | '
        '${verdict(correct >= 0.98 * flagged, flagged)} |',
      )
      ..writeln(
        '| Body words wrongly flagged | ${pct(wrongWords, body)} '
        '($wrongWords of $body) | ≤ 0.2% | '
        '${verdict(wrongWords <= 0.002 * body, body)} |',
      )
      ..writeln(
        '| Line-end hyphens joined as expected | ${pct(joined, hyphens)} '
        '($joined of $hyphens) | ≥ 95% | '
        '${verdict(joined >= 0.95 * hyphens, hyphens)} |',
      );
    if (notes.isNotEmpty) {
      out
        ..writeln()
        ..writeln('### Cleanup differences')
        ..writeln()
        ..writeAll(notes.take(80), '\n')
        ..writeln();
    }
    return out.toString();
  }
}
