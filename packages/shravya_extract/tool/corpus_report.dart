// Runs the PDF extractor over the corpus and writes the quality report
// (ST-02 spec section 6, tasks F4).
//
// Run from packages/shravya_extract:
//   dart run tool/corpus_report.dart
//
// Committed PDFs in corpus/pdf are reported to corpus/results/report.md.
// Your own PDFs in corpus/local (git-ignored) are reported to
// corpus/local/report.md, which is also ignored, so they never leave your
// machine.
import 'dart:convert';
import 'dart:io';

import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract/shravya_extract.dart';

import 'package:shravya_extract_core/corpus.dart';

const _corpus = '../../corpus';

Future<void> main(List<String> args) async {
  final committed = await _runSet(
    pdfDir: '$_corpus/pdf',
    truthDir: '$_corpus/pdf/ground-truth',
    title: 'Corpus report (committed PDFs)',
  );
  File('$_corpus/results/report.md')
    ..createSync(recursive: true)
    ..writeAsStringSync(committed);
  stdout.writeln(committed);

  if (Directory('$_corpus/local').existsSync()) {
    final local = await _runSet(
      pdfDir: '$_corpus/local',
      truthDir: '$_corpus/local/ground-truth',
      title: 'Corpus report (local PDFs, not committed)',
    );
    File('$_corpus/local/report.md').writeAsStringSync(local);
    stdout.writeln('Local report written to corpus/local/report.md');
  }
}

class _DocResult {
  _DocResult(this.file);
  final String file;
  String category = '-';
  String script = 'latin';
  String? error;
  int pages = 0;
  int ms = 0;
  int unmapped = 0;
  String verdict = '';
  int continuesCount = 0;
  int falseContinues = 0;
  int breaksChecked = 0;
  final List<PageScore> scores = [];
  List<Section> sections = const [];

  /// Each checked page's expected cleanup with our blocks on it (ST-06).
  final List<(ExpectedCleanup, List<Block>)> cleanup = [];
  String sectionSource = '-';
}

class _MemorySink implements ExtractionSink {
  final chunks = <TextChunk>[];
  @override
  Future<void> addChunk(TextChunk chunk) async => chunks.add(chunk);
  @override
  Future<void> complete(Manifest manifest) async {}
  @override
  Future<void> abort() async => chunks.clear();
}

Future<String> _runSet({
  required String pdfDir,
  required String truthDir,
  required String title,
}) async {
  final dir = Directory(pdfDir);
  final files = dir.existsSync()
      ? (dir
            .listSync()
            .whereType<File>()
            .where((f) => f.path.toLowerCase().endsWith('.pdf'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path)))
      : <File>[];
  final results = <_DocResult>[];
  for (final f in files) {
    results.add(await _runOne(f, truthDir));
  }
  return _render(title, results);
}

Future<_DocResult> _runOne(File f, String truthDir) async {
  final name = f.uri.pathSegments.last;
  final r = _DocResult(name);
  final sink = _MemorySink();
  final sw = Stopwatch()..start();
  try {
    final result = await const PdfExtractor().extract(
      ExtractionInput(
        path: f.path,
        fileName: name,
        documentId: '00000000-0000-4000-8000-000000000000',
      ),
      sink,
      options: const ExtractionOptions(
        validateOutput: true,
        maxBytes: 200 * 1024 * 1024,
      ),
    );
    r
      ..ms = sw.elapsedMilliseconds
      ..pages = result.manifest.pageCount
      ..unmapped = result.report.unmappedChars
      ..verdict = result.verdict.kind.name;
    final blocks = [for (final c in sink.chunks) ...c.blocks];
    r.continuesCount = blocks.where((b) => b.continues).length;
    final expectedCleanup = readExpectedCleanup(
      '../../corpus/cleanup/pdf/${name.replaceAll('.pdf', '')}.json',
    );
    for (final e in expectedCleanup ?? const <ExpectedCleanup>[]) {
      r.cleanup.add((
        e,
        [
          for (final b in blocks)
            if (b.page == e.page) b,
        ],
      ));
    }
    r
      ..sections = result.manifest.sections
      ..sectionSource = result.sectionSource.name;
    // The sections found, for writing and checking expected lists (ST-05,
    // CI artifact).
    if (!truthDir.contains('/local/')) {
      File(
          '${truthDir.replaceAll('/ground-truth', '')}/../results/extracted/'
          '${name.replaceAll('.pdf', '')}-sections.txt',
        )
        ..createSync(recursive: true)
        ..writeAsStringSync(
          [
            'Found by: ${r.sectionSource}',
            for (final x in r.sections)
              '${'  ' * (x.level - 1)}${x.title}  (level ${x.level}, page ${x.startPage})',
          ].join('\n'),
        );
    }

    final truthFile = File(
      '$truthDir/$name.json'.replaceAll('.pdf.json', '.json'),
    );
    if (truthFile.existsSync()) {
      final truth = jsonDecode(truthFile.readAsStringSync()) as Map;
      r
        ..category = truth['category'] as String? ?? '-'
        ..script = truth['script'] as String? ?? 'latin';
      for (final p in (truth['pages'] as List).cast<Map>()) {
        final n = p['page'] as int;
        final text = blocks
            .where((b) => b.page == n)
            .map((b) => b.text)
            .join('\n');
        // Our text for each checked page, to diagnose misses (CI artifact).
        final dump = File(
          '${truthDir.replaceAll('/ground-truth', '')}/../results/extracted/'
          '${name.replaceAll('.pdf', '')}-p$n.txt',
        );
        if (!truthDir.contains('/local/')) {
          dump
            ..createSync(recursive: true)
            ..writeAsStringSync(text);
          // Each block's role and margin, for writing and checking the
          // expected roles (ST-06, CI artifact; not part of the Linux and
          // macOS text comparison).
          File(
              '${truthDir.replaceAll('/ground-truth', '')}/../results/'
              'cleanup-drafts/${name.replaceAll('.pdf', '')}-p$n.txt',
            )
            ..createSync(recursive: true)
            ..writeAsStringSync(
              [
                for (final b in blocks.where((b) => b.page == n))
                  '${b.role.name}\t${result.blockStyles[b.id]?.margin ?? 'body'}'
                      '\t${b.text}',
              ].join('\n'),
            );
        }
        r.scores.add(
          scorePage(
            page: n,
            columns: p['columns'] as int? ?? 1,
            paragraphs: (p['paragraphs'] as List).cast<String>(),
            expectedLabel: p['label'] as String?,
            extractedText: text,
            extractedLabel: result.manifest.page(n)?.label,
          ),
        );
      }
      for (final b in (truth['pageBreaks'] as List? ?? const []).cast<Map>()) {
        final after = b['after'] as int;
        final got = blocks.any((x) => x.page == after && x.continues);
        r.breaksChecked++;
        if (got && b['continues'] == false) r.falseContinues++;
      }
    }
  } on ExtractionException catch (e) {
    r
      ..ms = sw.elapsedMilliseconds
      ..error = e.code == ExtractionErrors.internal
          ? 'internal: ${e.detail.split('\n').first}'
          : e.code;
  }
  return r;
}

String _pct(num x) => '${(x * 100).toStringAsFixed(1)}%';

String _render(String title, List<_DocResult> docs) {
  final b = StringBuffer()
    ..writeln('# $title')
    ..writeln()
    ..writeln(
      'Generated by `tool/corpus_report.dart` with $pdfExtractorName '
      '$pdfExtractorVersion. Do not edit by hand.',
    )
    ..writeln();
  if (docs.isEmpty) {
    b.writeln('No PDFs found.');
    return b.toString();
  }

  b
    ..writeln('## Per document')
    ..writeln()
    ..writeln(
      '| File | Category | Script | Pages | ms | Unmapped | Verdict | '
      'Checked pages | Completeness | Correct page | Order | Labels | '
      'continues (false/checked) | Result |',
    )
    ..writeln('|---|---|---|---:|---:|---:|---|---:|---:|---|---|---|---|---|');
  for (final d in docs) {
    final s = d.scores;
    final comp = s.isEmpty
        ? '-'
        : _pct(s.map((x) => x.completeness).reduce((a, b) => a + b) / s.length);
    String count(bool Function(PageScore) ok) =>
        s.isEmpty ? '-' : '${s.where(ok).length}/${s.length}';
    b.writeln(
      '| ${d.file} | ${d.category} | ${d.script} | ${d.pages} | ${d.ms} | '
      '${d.unmapped} | ${d.verdict} | ${s.length} | '
      '$comp | ${count((x) => x.pageOk)} | ${count((x) => x.orderOk)} | '
      '${count((x) => x.labelOk)} | '
      '${d.continuesCount} (${d.falseContinues}/${d.breaksChecked}) | '
      '${d.error ?? 'ok'} |',
    );
  }

  // Thresholds apply to latin-script documents (spec 6, Q1).
  final latin = docs.where((d) => d.script == 'latin').toList();
  // ST-07: the one scanned file in the corpus says so in its name.
  final wrongVerdict = [
    for (final d in docs)
      if (d.verdict != (d.file.contains('-scanned') ? 'scanned' : 'readable'))
        '${d.file} (${d.verdict.isEmpty ? (d.error ?? 'none') : d.verdict})',
  ];
  final pages = [for (final d in latin) ...d.scores];
  final single = pages.where((p) => p.columns <= 1).toList();
  final multi = pages.where((p) => p.columns > 1).toList();
  final checkedPages = latin.fold(0, (a, d) => a + d.pages);
  final falseCont = latin.fold(0, (a, d) => a + d.falseContinues);
  String rate(List<PageScore> ps, bool Function(PageScore) ok) =>
      ps.isEmpty ? '-' : _pct(ps.where(ok).length / ps.length);
  String verdict(List<PageScore> ps, bool Function(PageScore) ok, double t) =>
      ps.isEmpty
      ? 'no data'
      : (ps.where(ok).length / ps.length >= t ? 'PASS' : 'FAIL');
  final avgComp = pages.isEmpty
      ? 0.0
      : pages.map((p) => p.completeness).reduce((a, b) => a + b) / pages.length;
  final validOk = latin.where((d) => d.error == null).length;

  b
    ..writeln()
    ..writeln('## Against spec section 6 (latin-script documents)')
    ..writeln()
    ..writeln('| Measure | Result | Threshold | Verdict |')
    ..writeln('|---|---|---|---|')
    ..writeln(
      '| Correct page | ${rate(pages, (p) => p.pageOk)} | 100% | '
      '${verdict(pages, (p) => p.pageOk, 1.0)} |',
    )
    ..writeln(
      '| Labels | ${rate(pages, (p) => p.labelOk)} | 100% | '
      '${verdict(pages, (p) => p.labelOk, 1.0)} |',
    )
    ..writeln(
      '| Completeness (mean) | ${pages.isEmpty ? '-' : _pct(avgComp)} | ≥ 98% | '
      '${pages.isEmpty ? 'no data' : (avgComp >= 0.98 ? 'PASS' : 'FAIL')} |',
    )
    ..writeln(
      '| Reading order, single column | ${rate(single, (p) => p.orderOk)} | '
      '≥ 95% | ${verdict(single, (p) => p.orderOk, 0.95)} |',
    )
    ..writeln(
      '| Reading order, multi-column | ${rate(multi, (p) => p.orderOk)} | '
      '≥ 80% | ${verdict(multi, (p) => p.orderOk, 0.80)} |',
    )
    ..writeln(
      '| False continues per 100 pages | ${checkedPages == 0 ? '-' : (falseCont * 100 / checkedPages).toStringAsFixed(2)} | ≤ 1 | '
      '${checkedPages == 0 ? 'no data' : (falseCont * 100 / checkedPages <= 1 ? 'PASS' : 'FAIL')} |',
    )
    ..writeln(
      '| Passes ST-01 validation | $validOk/${latin.length} | 100% | '
      '${latin.isEmpty ? 'no data' : (validOk == latin.length ? 'PASS' : 'FAIL')} |',
    )
    ..writeln(
      '| Verdict as expected (ST-07): `scanned` for the scanned file, '
      '`readable` for the rest | ${docs.length - wrongVerdict.length}/'
      '${docs.length} | all | '
      '${docs.isEmpty ? 'no data' : (wrongVerdict.isEmpty ? 'PASS' : 'FAIL: ${wrongVerdict.join(', ')}')} |',
    );

  final failing = [
    for (final d in docs)
      for (final p in d.scores)
        if (!p.pageOk || !p.orderOk || !p.labelOk) (d, p),
  ];
  if (failing.isNotEmpty) {
    b
      ..writeln()
      ..writeln('## Pages that missed a threshold')
      ..writeln()
      ..writeln(
        '| File | Page | Columns | Completeness | Order | Label (expected / got) |',
      )
      ..writeln('|---|---:|---:|---:|---|---|');
    for (final (d, p) in failing) {
      b.writeln(
        '| ${d.file} | ${p.page} | ${p.columns} | ${_pct(p.completeness)} | '
        '${p.orderOk ? 'ok' : 'wrong'} | ${p.expectedLabel ?? 'none'} / '
        '${p.actualLabel ?? 'none'} |',
      );
    }
  }
  final cleanup = CleanupReport();
  for (final d in docs) {
    for (final (e, blocks) in d.cleanup) {
      cleanup.add(d.file, e, blocks);
    }
  }
  b
    ..writeln()
    ..write(cleanup.markdown());
  final sections = SectionReport();
  for (final d in docs) {
    if (d.error != null) continue;
    sections.add(
      d.file,
      d.sections,
      d.sectionSource,
      readExpectedSections(
        '../../corpus/sections/pdf/${d.file.replaceAll('.pdf', '')}.json',
      ),
    );
  }
  b
    ..writeln()
    ..write(sections.markdown());
  return b.toString();
}
