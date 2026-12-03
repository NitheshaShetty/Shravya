// Section scoring for the corpus reports (ST-05 spec 6, task E3): an
// extracted section list against the expected one in corpus/sections/.
import 'dart:convert';
import 'dart:io';

import 'package:shravya_contracts/shravya_contracts.dart';

/// One expected section. [page] is null where Shravya's own pages are the
/// only pages (DOCX, TXT).
class ExpectedSection {
  const ExpectedSection(this.title, this.level, this.page);
  final String title;
  final int level;
  final int? page;
}

/// An expected list from `corpus/sections/<format>/<base>.json`, or null
/// when there is none.
({String source, List<ExpectedSection> sections})? readExpectedSections(
  String path,
) {
  final f = File(path);
  if (!f.existsSync()) return null;
  final j = jsonDecode(f.readAsStringSync()) as Map;
  return (
    source: j['source'] as String,
    sections: [
      for (final s in (j['sections'] as List).cast<Map>())
        ExpectedSection(
          s['title'] as String,
          s['level'] as int,
          s['page'] as int?,
        ),
    ],
  );
}

/// How a produced section list compares with the expected one.
class SectionScore {
  SectionScore(this.expected, this.produced);
  final int expected;
  final int produced;

  /// Expected sections found (same level, matching title).
  int found = 0;

  /// Of those with an expected page, how many start on it.
  int pageChecked = 0;
  int pageOk = 0;

  /// Titles of expected sections not found, and of produced sections that
  /// match nothing expected.
  final List<String> missing = [];
  final List<String> extra = [];

  /// Recall: found over expected (1 when nothing is expected).
  double get recall => expected == 0 ? 1 : found / expected;

  /// Precision: matched produced sections over produced (1 when none).
  double get precision => produced == 0 ? 1 : found / produced;
}

/// Matches [expected] to [produced] in document order (each section used
/// once), by level and title (spec 6).
SectionScore scoreSections(
  List<ExpectedSection> expected,
  List<Section> produced,
) {
  final score = SectionScore(expected.length, produced.length);
  // Where pages are known (PDF), order within one page is not scored: a
  // page's reading order can differ from its outline's (a chapter title
  // banner read after the text beside it). Both lists are put in page
  // order, and by title within a page.
  if (expected.isNotEmpty && expected.every((e) => e.page != null)) {
    expected = [...expected]
      ..sort((a, b) {
        final p = a.page!.compareTo(b.page!);
        return p != 0 ? p : _key(a.title).compareTo(_key(b.title));
      });
    produced = [...produced]
      ..sort((a, b) {
        final p = a.startPage.compareTo(b.startPage);
        return p != 0 ? p : _key(a.title).compareTo(_key(b.title));
      });
  }
  // The longest in-order matching (a longest common subsequence), so one
  // repeated title ("Introduction" in every chapter) can't pull the
  // matching out of step.
  final n = expected.length, m = produced.length;
  bool same(int i, int j) =>
      produced[j].level == expected[i].level &&
      titlesMatch(expected[i].title, produced[j].title);
  final best = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      best[i][j] = same(i, j)
          ? best[i + 1][j + 1] + 1
          : (best[i + 1][j] > best[i][j + 1] ? best[i + 1][j] : best[i][j + 1]);
    }
  }
  final used = List<bool>.filled(m, false);
  var i = 0, j = 0;
  while (i < n && j < m) {
    if (same(i, j) && best[i][j] == best[i + 1][j + 1] + 1) {
      used[j] = true;
      score.found++;
      final e = expected[i];
      if (e.page != null) {
        score.pageChecked++;
        if (produced[j].startPage == e.page) score.pageOk++;
      }
      i++;
      j++;
    } else if (best[i + 1][j] >= best[i][j + 1]) {
      score.missing.add(expected[i].title);
      i++;
    } else {
      j++;
    }
  }
  for (; i < n; i++) {
    score.missing.add(expected[i].title);
  }
  for (var k = 0; k < m; k++) {
    if (!used[k]) score.extra.add(produced[k].title);
  }
  return score;
}

String _key(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '');

final _control = RegExp(r'[\x00-\x1F\x7F]');

/// Leading section or list numbering: "2.1 ", "7.2.10. ", "3) ".
final _leadingNumber = RegExp(r'^[\p{N}.\s)]+(?=\p{L})', unicode: true);

/// Titles match when, with case, spaces, punctuation and leading numbering
/// ignored:
/// - they are equal; or
/// - one was cut short (ends with "…", ST-05 spec 4.1) and is the start of
///   the other; or
/// - both are long (20 or more letters and digits) and their starts agree
///   for at least 80% of the shorter one.
/// Short titles must be equal, so "CHAPTER LX." never matches "CHAPTER LXI.".
bool titlesMatch(String a, String b) {
  // Control characters (a BEL in some outlines) count as spaces.
  a = a.replaceAll(_control, ' ').trim();
  b = b.replaceAll(_control, ' ').trim();
  final x = _key(a.replaceFirst(_leadingNumber, ''));
  final y = _key(b.replaceFirst(_leadingNumber, ''));
  if (x.isEmpty || y.isEmpty) return x == y;
  if (x == y) return true;
  if (a.trimRight().endsWith('…') && y.startsWith(x)) return true;
  if (b.trimRight().endsWith('…') && x.startsWith(y)) return true;
  final shorter = x.length < y.length ? x.length : y.length;
  if (shorter < 20) return false;
  var n = 0;
  while (n < shorter && x[n] == y[n]) {
    n++;
  }
  return n >= 0.8 * shorter;
}

/// The "Sections" part of a corpus report (ST-05 spec 6), over many files.
class SectionReport {
  final StringBuffer _rows = StringBuffer();
  final StringBuffer _notes = StringBuffer();

  /// Per expected source (`outline`, `styles`, `chapters`, `hand`): expected,
  /// found and produced counts.
  final Map<String, List<int>> _bySource = {};
  int _pageChecked = 0, _pageOk = 0;
  int _noneFiles = 0, _noneOk = 0;

  /// Adds one file: its produced [sections], how they were found
  /// ([foundBy]), and the expected list (null when there is none yet).
  void add(
    String name,
    List<Section> sections,
    String foundBy,
    ({String source, List<ExpectedSection> sections})? expected,
  ) {
    if (expected == null) {
      _rows.writeln(
        '| $name | - | $foundBy | ${sections.length} | - | - | - | - |',
      );
      return;
    }
    final s = scoreSections(expected.sections, sections);
    final t = _bySource.putIfAbsent(expected.source, () => [0, 0, 0]);
    t[0] += s.expected;
    t[1] += s.found;
    t[2] += s.produced;
    _pageChecked += s.pageChecked;
    _pageOk += s.pageOk;
    if (expected.sections.isEmpty) {
      _noneFiles++;
      if (sections.isEmpty) _noneOk++;
    }
    String pct(double v) => '${(100 * v).toStringAsFixed(1)}%';
    _rows.writeln(
      '| $name | ${expected.source} | $foundBy | ${s.produced} | '
      '${s.expected} | ${s.found} | ${pct(s.recall)} | ${pct(s.precision)} |',
    );
    for (final m in s.missing.take(5)) {
      _notes.writeln('- $name: expected, not found: "${_short(m)}"');
    }
    if (s.missing.length > 5) {
      _notes.writeln('- $name: … and ${s.missing.length - 5} more not found');
    }
    for (final x in s.extra.take(5)) {
      _notes.writeln('- $name: found, not expected: "${_short(x)}"');
    }
    if (s.extra.length > 5) {
      _notes.writeln('- $name: … and ${s.extra.length - 5} more not expected');
    }
  }

  /// The report part, with the spec 6 thresholds.
  String markdown() {
    String pct(int a, int b) =>
        b == 0 ? '-' : '${(100 * a / b).toStringAsFixed(1)}%';
    String verdict(int a, int b, double t) =>
        b == 0 ? 'no data' : (a / b >= t ? 'PASS' : 'FAIL');
    final out = StringBuffer()
      ..writeln('## Sections (ST-05)')
      ..writeln()
      ..writeln(
        '| File | Expected from | Found by | Sections | Expected | Found | '
        'Recall | Precision |',
      )
      ..writeln('|---|---|---|---:|---:|---:|---:|---:|')
      ..write(_rows)
      ..writeln()
      ..writeln('| Measure | Result | Threshold | Verdict |')
      ..writeln('|---|---|---|---|');
    const names = {
      'outline': 'PDF outline entries found as sections',
      'styles': 'DOCX Heading 1 to 3 found as sections',
      'chapters': 'TXT chapter lines found as sections',
      'hand': 'PDF without an outline: expected sections found (recall)',
    };
    for (final MapEntry(key: src, value: t) in _bySource.entries) {
      final threshold = src == 'hand' ? 0.9 : 1.0;
      out.writeln(
        '| ${names[src] ?? src} | ${pct(t[1], t[0])} | '
        '${src == 'hand' ? '≥ 90%' : '100%'} | ${verdict(t[1], t[0], threshold)} |',
      );
      if (src == 'hand') {
        out.writeln(
          '| PDF without an outline: detected sections that are expected '
          '(precision) | ${pct(t[1], t[2])} | ≥ 90% | '
          '${verdict(t[1], t[2], 0.9)} |',
        );
      }
    }
    out
      ..writeln(
        '| Found sections on the expected start page | '
        '${pct(_pageOk, _pageChecked)} | 100% | '
        '${verdict(_pageOk, _pageChecked, 1)} |',
      )
      ..writeln(
        '| Files with no sections reported as having none | '
        '${pct(_noneOk, _noneFiles)} | 100% | '
        '${verdict(_noneOk, _noneFiles, 1)} |',
      );
    if (_notes.isNotEmpty) {
      out
        ..writeln()
        ..writeln('### Section differences')
        ..writeln()
        ..write(_notes);
    }
    return out.toString();
  }
}

String _short(String s) => s.length <= 60 ? s : '${s.substring(0, 60)}…';
