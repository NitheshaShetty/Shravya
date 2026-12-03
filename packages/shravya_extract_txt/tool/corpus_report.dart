// Runs the TXT extractor over the corpus and writes the quality report
// (ST-04 spec section 6, task G4).
//
// Run from packages/shravya_extract_txt:
//   dart run tool/corpus_report.dart [--reference DIR]
//
// DIR holds each file's reference text from `corpus/txt/reference.py text
// DIR` (Python's codecs, independent of the extractor), for the "every
// character" check. Without it, that check is skipped.
//
// Writes corpus/results/txt-report.md for corpus/txt, and
// corpus/local/txt-report.md for your own files in corpus/local (never
// committed).
import 'dart:convert';
import 'dart:io';

import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/corpus.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:shravya_extract_core/testing.dart';
import 'package:shravya_extract_txt/shravya_extract_txt.dart';

const _corpus = '../../corpus/txt';
const _local = '../../corpus/local';

/// Python codec names in the ground truth, as (encoding, had a BOM).
const _expected = {
  'utf-8': (TxtEncoding.utf8, false),
  'utf-8-sig': (TxtEncoding.utf8, true),
  'cp1252': (TxtEncoding.windows1252, false),
  'utf-16': (TxtEncoding.utf16le, true),
  'utf-16-le': (TxtEncoding.utf16le, false),
  'utf-16-be': (TxtEncoding.utf16be, false),
};

Future<void> main(List<String> args) async {
  final i = args.indexOf('--reference');
  final reference = i >= 0 && i + 1 < args.length ? args[i + 1] : null;
  final committed = await _runSet(
    dir: _corpus,
    truthDir: '$_corpus/ground-truth',
    reference: reference,
    title: 'TXT corpus report (ST-04)',
  );
  File('../../corpus/results/txt-report.md').writeAsStringSync(committed);
  stdout.write(committed);
  if (Directory(_local).existsSync() &&
      Directory(_local).listSync().any((f) => f.path.endsWith('.txt'))) {
    final local = await _runSet(
      dir: _local,
      truthDir: '$_local/ground-truth',
      reference: null,
      title: 'TXT report for your own files (not committed)',
    );
    File('$_local/txt-report.md').writeAsStringSync(local);
    stdout.writeln('\nLocal report written to corpus/local/txt-report.md');
  }
}

class _Run {
  _Run(this.result, this.sink, this.ms);
  final TxtExtractionResult result;
  final RecordingSink sink;
  final int ms;

  List<Block> get blocks => [for (final c in sink.chunks) ...c.blocks];
  String get allText => blocks.map((b) => b.text).join('\n');

  /// Manifest and chunks as JSON, to compare two runs byte for byte.
  String get json => jsonEncode({
    'manifest': result.manifest.toJson(),
    'chunks': [for (final c in sink.chunks) c.toJson()],
  });
}

Future<_Run?> _extract(File f) async {
  final sink = RecordingSink();
  final sw = Stopwatch()..start();
  try {
    final r = await TxtExtractor(clock: () => DateTime.utc(2026, 12, 2))
        .extract(
          ExtractionInput(
            path: f.path,
            fileName: f.uri.pathSegments.last,
            documentId: '3a7b9c1d-2e4f-4a6b-8c0d-1e2f3a4b5c6d',
          ),
          sink,
          options: const ExtractionOptions(validateOutput: true),
        );
    return _Run(r, sink, sw.elapsedMilliseconds);
  } on ExtractionException catch (e) {
    stderr.writeln('${f.path}: ${e.code} ${e.detail.split('\n').first}');
    return null;
  }
}

String _pct(int ok, int all) =>
    all == 0 ? '-' : '${(100 * ok / all).toStringAsFixed(1)}%';

String _verdict(int ok, int all, double threshold) =>
    all == 0 ? 'no data' : (ok / all >= threshold ? 'PASS' : 'FAIL');

final _space = RegExp(r'\s+');

Future<String> _runSet({
  required String dir,
  required String truthDir,
  required String? reference,
  required String title,
}) async {
  final files = Directory(dir).existsSync()
      ? (Directory(dir)
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.txt'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path)))
      : <File>[];
  final rows = StringBuffer();
  final sections = SectionReport();
  final notes = StringBuffer();
  var valid = 0, encOk = 0, encChecked = 0;
  var passages = 0, orderOk = 0;
  var complete = 0.0;
  var charsOk = 0, charsChecked = 0;
  var breaks = 0, atSentence = 0, sized = 0, inRange = 0;
  var same = 0;
  final notReadable = <String>[]; // ST-07: every corpus file is readable

  for (final f in files) {
    final name = f.uri.pathSegments.last;
    final base = name.substring(0, name.length - 4);
    final run = await _extract(f);
    final again = await _extract(f);
    if (run == null || again == null) {
      rows.writeln('| $name | ERROR | | | | | | | | | |');
      notReadable.add('$name (error)');
      continue;
    }
    valid++;
    final r = run.result;
    final truthFile = File('$truthDir/$base.json');
    final truth = truthFile.existsSync()
        ? jsonDecode(truthFile.readAsStringSync()) as Map
        : null;

    // Encoding (spec 6).
    var encCell = '${r.encoding.name}${r.hadBom ? ' + BOM' : ''}';
    final want = _expected[truth?['encoding']];
    if (want != null) {
      encChecked++;
      if (want == (r.encoding, r.hadBom)) {
        encOk++;
      } else {
        encCell += ' (expected ${want.$1.name}${want.$2 ? ' + BOM' : ''})';
      }
    }

    // Sample passages: text and order.
    final all = run.allText;
    for (final p in (truth?['passages'] as List? ?? const []).cast<Map>()) {
      final paragraphs = (p['paragraphs'] as List).cast<String>();
      passages++;
      complete += completeness(paragraphs.join(' '), all);
      if (readingOrderOk(paragraphs, all)) orderOk++;
    }

    // Every character, against Python's reading.
    var charCell = '-';
    final ref = reference == null ? null : File('$reference/$name');
    if (ref != null && ref.existsSync()) {
      charsChecked++;
      final want = ref.readAsStringSync();
      final got = run.blocks.map((b) => b.text.replaceAll(_space, '')).join();
      if (got == want) {
        charsOk++;
        charCell = 'all ${want.length}';
      } else {
        var at = 0;
        while (at < got.length && at < want.length && got[at] == want[at]) {
          at++;
        }
        charCell = 'differs at $at';
        notes.writeln(
          '- $name: text differs from the reference at character $at: '
          'ours "${_around(got, at)}", reference "${_around(want, at)}"',
        );
      }
    }

    // Page sizes and break kinds (spec 4.3).
    final perPage = <int, List<Block>>{};
    for (final b in run.blocks) {
      perPage.putIfAbsent(b.page, () => []).add(b);
    }
    final n = r.manifest.totals.pages;
    var fileSentence = 0, fileForced = 0, fileIn = 0;
    final sizes = <int>[];
    for (var p = 1; p < n; p++) {
      final page = perPage[p] ?? const <Block>[];
      if (page.isEmpty) continue;
      final words = page.fold(0, (s, b) => s + b.text.split(' ').length);
      sizes.add(words);
      if (words >= 300 && words <= 500) fileIn++;
      final last = page.last;
      final sentence =
          !last.continues || sentenceEnds('${last.text} x').isNotEmpty;
      if (sentence) {
        fileSentence++;
      } else {
        fileForced++;
        notes.writeln(
          '- $name, page $p: breaks mid-sentence (forced): '
          '"…${_tail(last.text)}"',
        );
      }
    }
    breaks += sizes.length;
    atSentence += fileSentence;
    sized += sizes.length;
    inRange += fileIn;

    final identical = run.json == again.json;
    if (identical) same++;

    sizes.sort();
    final sizeCell = sizes.isEmpty
        ? '-'
        : '${sizes.first} to ${sizes.last} (median ${sizes[sizes.length ~/ 2]})';
    final verdictKind = r.verdict.kind;
    if (verdictKind != VerdictKind.readable) {
      notReadable.add('$name (${verdictKind.name})');
    }
    rows.writeln(
      '| $name | $encCell | ${r.mode.name} | $n | '
      '${r.manifest.totals.words} | ${verdictKind.name} | $sizeCell | '
      '${_pct(fileIn, sizes.length)} | $fileForced | $charCell | '
      '${identical ? 'yes' : 'NO'} | ${run.ms} |',
    );
    sections.add(
      name,
      r.manifest.sections,
      r.sectionSource.name,
      readExpectedSections('../../corpus/sections/txt/$base.json'),
    );
  }

  final out = StringBuffer()
    ..writeln('# $title')
    ..writeln()
    ..writeln(
      'Extractor $txtExtractorName $txtExtractorVersion. ${files.length} files. '
      'Every file is run twice with ST-01 validation on.',
    )
    ..writeln()
    ..writeln(
      '| File | Encoding found | Paragraphs | Pages | Words | Verdict | '
      'Words a page '
      '(all but the last) | 300 to 500 | Mid-sentence breaks | '
      'Every character | Same output | ms |',
    )
    ..writeln('|---|---|---|---:|---:|---|---|---:|---:|---|---|---:|')
    ..write(rows)
    ..writeln()
    ..writeln('## Spec section 6')
    ..writeln()
    ..writeln('| Measure | Result | Threshold | Verdict |')
    ..writeln('|---|---|---|---|')
    ..writeln(
      '| Encoding detected correctly | ${_pct(encOk, encChecked)} | 100% | '
      '${_verdict(encOk, encChecked, 1)} |',
    )
    ..writeln(
      '| Text completeness (mean over passages) | '
      '${passages == 0 ? '-' : '${(100 * complete / passages).toStringAsFixed(1)}%'} | '
      '≥ 99.5% | ${passages == 0 ? 'no data' : (complete / passages >= 0.995 ? 'PASS' : 'FAIL')} |',
    )
    ..writeln(
      '| Every character, against Python\'s reading | '
      '${reference == null ? 'not run (no --reference)' : '$charsOk of $charsChecked files'} | '
      '100% | ${reference == null ? '-' : _verdict(charsOk, charsChecked, 1)} |',
    )
    ..writeln(
      '| Reading order on sample passages | ${_pct(orderOk, passages)} | '
      '100% | ${_verdict(orderOk, passages, 1)} |',
    )
    ..writeln(
      '| Page breaks at a sentence or paragraph end | '
      '${_pct(atSentence, breaks)} | 100% | ${_verdict(atSentence, breaks, 1)} |',
    )
    ..writeln(
      '| Pages of 300 to 500 words (all but the last page of each file) | '
      '${_pct(inRange, sized)} | ≥ 95% | ${_verdict(inRange, sized, 0.95)} |',
    )
    ..writeln(
      '| Same output on every run | $same of ${files.length} files | 100% | '
      '${_verdict(same, files.length, 1)} |',
    )
    ..writeln(
      '| Passes ST-01 validation | $valid/${files.length} | 100% | '
      '${_verdict(valid, files.length, 1)} |',
    )
    ..writeln(
      '| Verdict `readable` (ST-07) | '
      '${files.length - notReadable.length}/${files.length} | all | '
      '${files.isEmpty ? 'no data' : (notReadable.isEmpty ? 'PASS' : 'FAIL: ${notReadable.join(', ')}')} |',
    );
  if (notes.isNotEmpty) {
    out
      ..writeln()
      ..writeln('## Notes')
      ..writeln()
      ..write(notes);
  }
  out
    ..writeln()
    ..write(sections.markdown());
  return out.toString();
}

String _around(String s, int at) {
  final from = at < 20 ? 0 : at - 20;
  final to = at + 20 > s.length ? s.length : at + 20;
  return s.substring(from, to);
}

String _tail(String s) => s.length <= 50 ? s : s.substring(s.length - 50);
