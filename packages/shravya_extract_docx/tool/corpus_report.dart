// Runs the DOCX extractor over the corpus and writes the quality report
// (ST-03 spec section 6, task F6).
//
// Run from packages/shravya_extract_docx:
//   dart run tool/corpus_report.dart
//
// Every file runs twice: `auto` (Word's last layout where the file has it)
// and `estimateOnly` (Word's layout ignored), so the estimate is measured
// against Word's own pages. Committed files in corpus/docx are reported to
// corpus/results/docx-report.md; your own files in corpus/local (git-ignored)
// to corpus/local/docx-report.md.
import 'dart:convert';
import 'dart:io';

import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/corpus.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:shravya_extract_docx/shravya_extract_docx.dart';

const _corpus = '../../corpus';

/// `--drafts OUT.md`: score against the unchecked drafts and write the
/// report to OUT.md instead of corpus/results (for checking the drafts).
Future<void> main(List<String> args) async {
  final i = args.indexOf('--drafts');
  final drafts = i >= 0;
  final committed = await _runSet(
    dir: '$_corpus/docx',
    truthDir: drafts
        ? '$_corpus/docx/ground-truth/drafts'
        : '$_corpus/docx/ground-truth',
    title: drafts
        ? 'DOCX corpus report (UNCHECKED DRAFTS)'
        : 'DOCX corpus report (committed files)',
  );
  if (drafts) {
    File(args[i + 1]).writeAsStringSync(committed);
    stdout.writeln(committed);
    return;
  }
  File('$_corpus/results/docx-report.md')
    ..createSync(recursive: true)
    ..writeAsStringSync(committed);
  stdout.writeln(committed);
  if (Directory('$_corpus/local').existsSync()) {
    final local = await _runSet(
      dir: '$_corpus/local',
      truthDir: '$_corpus/local/ground-truth',
      title: 'DOCX corpus report (local files, not committed)',
    );
    File('$_corpus/local/docx-report.md').writeAsStringSync(local);
    stdout.writeln('Local report written to corpus/local/docx-report.md');
  }
}

class _Sink implements ExtractionSink {
  final chunks = <TextChunk>[];
  @override
  Future<void> addChunk(TextChunk chunk) async => chunks.add(chunk);
  @override
  Future<void> complete(Manifest manifest) async {}
  @override
  Future<void> abort() async {}
}

class _Run {
  _Run(this.result, this.blocks, this.ms);
  final DocxExtractionResult result;
  final List<Block> blocks;
  final int ms;

  String pageText(int n) =>
      blocks.where((b) => b.page == n).map((b) => b.text).join('\n');

  String get allText => blocks.map((b) => b.text).join('\n');

  /// How many of [paragraphs] start on page [n]: each is looked for by its
  /// first 40 (then 20) characters. Not `completeness`: a short passage's
  /// letters are found, in order, in almost any full page, so a page check
  /// by `completeness` passes on wrong pages (found 2026-12-02, F5).
  int foundOn(List<String> paragraphs, int n) {
    final t = pageText(n);
    return paragraphs.where((p) => findParagraph(p, t) >= 0).length;
  }

  bool onPage(List<String> paragraphs, int n) =>
      foundOn(paragraphs, n) == paragraphs.length;

  /// Ranks a page: 2 for each paragraph found whole, 1 for each found only by
  /// its start (so a repeated opening sentence picks the right copy).
  int _score(List<String> paragraphs, int n) {
    final t = pageText(n);
    final whole = normForScore(t);
    var s = 0;
    for (final p in paragraphs) {
      if (whole.contains(normForScore(p))) {
        s += 2;
      } else if (findParagraph(p, t) >= 0) {
        s += 1;
      }
    }
    return s;
  }

  /// The first page holding most of [paragraphs], searching the whole
  /// document.
  int? bestPage(List<String> paragraphs) {
    int? best;
    var bestCount = 0;
    for (var p = 1; p <= result.manifest.totals.pages; p++) {
      final c = _score(paragraphs, p);
      if (c > bestCount) {
        bestCount = c;
        best = p;
      }
    }
    return best;
  }
}

Future<_Run?> _extract(File f, PaginationMode mode) async {
  final sink = _Sink();
  final sw = Stopwatch()..start();
  try {
    final r = await DocxExtractor(paginationMode: mode).extract(
      ExtractionInput(
        path: f.path,
        fileName: f.uri.pathSegments.last,
        documentId: '3a7b9c1d-2e4f-4a6b-8c0d-1e2f3a4b5c6d',
      ),
      sink,
      options: const ExtractionOptions(validateOutput: true),
    );
    return _Run(r, [
      for (final c in sink.chunks) ...c.blocks,
    ], sw.elapsedMilliseconds);
  } on ExtractionException catch (e) {
    stderr.writeln('${f.path}: ${e.code} ${e.detail.split('\n').first}');
    return null;
  }
}

String _pct(int ok, int all) =>
    all == 0 ? '-' : '${(100 * ok / all).toStringAsFixed(1)}%';

Future<String> _runSet({
  required String dir,
  required String truthDir,
  required String title,
}) async {
  final files = Directory(dir).existsSync()
      ? (Directory(dir)
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.docx'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path)))
      : <File>[];
  final rows = StringBuffer();
  final sections = SectionReport();
  var valid = 0, latin = 0;
  var passages = 0, complete = 0.0, orderOk = 0;
  var wordPassages = 0, onWordPage = 0; // checked in Word for the web
  var draftPassages = 0, onDraftPage = 0; // drafted from the file
  var totalFiles = 0, totalWithin2 = 0;
  final totalMisses = <String>[];
  var estPassages = 0, within1 = 0;
  var wordFiles = 0, countWithin10 = 0;
  final misses = StringBuffer();
  final notReadable = <String>[]; // ST-07: every corpus file is readable

  for (final f in files) {
    final name = f.uri.pathSegments.last;
    final base = name.substring(0, name.length - 5);
    final auto = await _extract(f, PaginationMode.auto);
    final est = await _extract(f, PaginationMode.estimateOnly);
    final truthFile = File('$truthDir/$base.json');
    final truth = truthFile.existsSync()
        ? jsonDecode(truthFile.readAsStringSync()) as Map
        : null;
    final script = truth?['script'] as String? ?? 'latin';
    final wordPages = truth?['wordPages'] as int?;
    if (script == 'latin') latin++;
    if (auto == null || est == null) {
      rows.writeln('| $name | ERROR | | | | | | | | |');
      notReadable.add('$name (error)');
      continue;
    }
    if (script == 'latin') valid++;
    final counts = auto.result.counts;

    var fileOnPage = 0, filePaged = 0, fileWithin = 0, fileEst = 0;
    for (final p in (truth?['pages'] as List? ?? const []).cast<Map>()) {
      final paragraphs = (p['paragraphs'] as List).cast<String>();
      final page = p['page'] as int?;
      passages++;
      final c = completeness(paragraphs.join(' '), auto.allText);
      complete += c;
      if (readingOrderOk(paragraphs, auto.allText)) orderOk++;
      if (page == null) continue;
      filePaged++;
      if (auto.result.usedWordLayout) {
        final checked = p['checkedInWord'] == true;
        final ok = auto.onPage(paragraphs, page);
        if (checked) {
          wordPassages++;
          if (ok) onWordPage++;
        } else {
          draftPassages++;
          if (ok) onDraftPage++;
        }
        if (ok) {
          fileOnPage++;
        } else {
          misses.writeln(
            '- $name, ${checked ? 'Word for the web' : 'drafted'} page $page: '
            'found on page ${auto.bestPage(paragraphs) ?? '-'}: '
            '"${paragraphs.first.length > 60 ? paragraphs.first.substring(0, 60) : paragraphs.first}"',
          );
        }
      }
      // The estimate is gated only against pages checked in Word for the
      // web; drafted pages can be wrong (spec 6).
      if (p['checkedInWord'] == true) {
        estPassages++;
        fileEst++;
        final got = est.bestPage(paragraphs);
        if (got != null && (got - page).abs() <= 1) {
          within1++;
          fileWithin++;
        }
      }
    }
    final estPages = est.result.manifest.totals.pages;
    final autoPages = auto.result.manifest.totals.pages;
    // Word's layout total against Word's saved count (gated, spec 6).
    if (wordPages != null && wordPages > 0 && auto.result.usedWordLayout) {
      totalFiles++;
      if ((autoPages - wordPages).abs() <= 0.02 * wordPages + 0.5) {
        totalWithin2++;
      } else {
        totalMisses.add('$name ($autoPages against $wordPages)');
      }
    }
    String countCell = '-';
    // Files whose saved count is Word's own current layout (ground truth
    // `wordLayout`), even when the extractor estimates them (H3: MMR).
    if (wordPages != null && wordPages > 0 && truth?['wordLayout'] == true) {
      wordFiles++;
      final off = (estPages - wordPages).abs() / wordPages;
      if (off <= 0.10) countWithin10++;
      countCell =
          '${(100 * (estPages - wordPages) / wordPages).toStringAsFixed(0)}%';
    }
    final verdictKind = auto.result.verdict.kind;
    if (verdictKind != VerdictKind.readable) {
      notReadable.add('$name (${verdictKind.name})');
    }
    rows.writeln(
      '| $name | ${wordPages ?? '-'} | ${auto.result.manifest.totals.pages}'
      '${auto.result.usedWordLayout ? '' : ' (est.)'} | $estPages | $countCell | '
      '${filePaged == 0 || !auto.result.usedWordLayout ? '-' : '$fileOnPage/$filePaged'} | '
      '${fileEst == 0 ? '-' : '$fileWithin/$fileEst'} | '
      '${auto.result.manifest.totals.words} | ${verdictKind.name} | '
      '${auto.ms + est.ms} | '
      'fn ${counts.footnotes}, eq ${counts.equations}, img ${counts.images} |',
    );
    sections.add(
      name,
      auto.result.manifest.sections,
      auto.result.sectionSource.name,
      readExpectedSections('../../corpus/sections/docx/$base.json'),
    );
  }

  String verdict(double v, double t) => v >= t ? 'PASS' : 'FAIL';
  final completenessMean = passages == 0 ? 0.0 : complete / passages;
  final b = StringBuffer()
    ..writeln('# $title')
    ..writeln()
    ..writeln(
      'Extractor $docxExtractorName $docxExtractorVersion. ${files.length} files.',
    )
    ..writeln()
    ..writeln(
      '| File | Word pages | Auto pages | Estimated pages | Estimate vs Word | '
      "Passages on Word's page | Estimate within ±1 | Words | Verdict | ms | "
      'Not read |',
    )
    ..writeln('|---|---:|---:|---:|---:|---:|---:|---:|---|---:|---|')
    ..write(rows)
    ..writeln()
    ..writeln('## Spec section 6')
    ..writeln()
    ..writeln('| Measure | Result | Threshold | Verdict |')
    ..writeln('|---|---|---|---|')
    ..writeln(
      '| Text completeness (mean over passages) | '
      '${(100 * completenessMean).toStringAsFixed(1)}% | ≥ 99% | '
      '${passages == 0 ? 'no data' : verdict(completenessMean, 0.99)} |',
    )
    ..writeln(
      '| Reading order on sample passages | ${_pct(orderOk, passages)} | 100% | '
      '${passages == 0 ? 'no data' : verdict(orderOk / passages, 1)} |',
    )
    ..writeln(
      "| Word's layout: page total within 2% of Word's saved count | "
      '${_pct(totalWithin2, totalFiles)} of files | all | '
      '${totalFiles == 0 ? 'no data' : (totalWithin2 == totalFiles ? 'PASS' : 'FAIL: ${totalMisses.join(', ')}')} |',
    )
    ..writeln(
      // Reported only since H3 (2026-12-02): Word for the web's layout is
      // not desktop Word's, so its pages cannot gate.
      "| Word's layout: passage on the page Word for the web shows (reported only) | "
      '${_pct(onWordPage, wordPassages)} | - | - |',
    )
    ..writeln(
      "| Word's layout: passage on the drafted page (reported only) | "
      '${_pct(onDraftPage, draftPassages)} | - | - |',
    )
    ..writeln(
      "| Estimated: passage within ±1 page of the page Word for the web shows (reported only) | "
      '${_pct(within1, estPassages)} | - | - |',
    )
    ..writeln(
      "| Estimated page count within 10% of Word's | ${_pct(countWithin10, wordFiles)} of files | ≥ 80% | "
      '${wordFiles == 0 ? 'no data' : verdict(countWithin10 / wordFiles, 0.8)} |',
    )
    ..writeln(
      '| Passes ST-01 validation | $valid/$latin | 100% | '
      '${latin == 0 ? 'no data' : (valid == latin ? 'PASS' : 'FAIL')} |',
    )
    ..writeln(
      '| Verdict `readable` (ST-07) | '
      '${files.length - notReadable.length}/${files.length} | all | '
      '${files.isEmpty ? 'no data' : (notReadable.isEmpty ? 'PASS' : 'FAIL: ${notReadable.join(', ')}')} |',
    );
  if (misses.isNotEmpty) {
    b
      ..writeln()
      ..writeln("## Passages not on Word's page")
      ..writeln()
      ..write(misses);
  }
  b
    ..writeln()
    ..write(sections.markdown());
  return b.toString();
}
