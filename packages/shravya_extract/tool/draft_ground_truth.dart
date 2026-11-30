// Drafts ground truth for corpus PDFs that don't have any yet (tasks F3).
//
// The text comes from Poppler's `pdftotext`, a different engine from ours, so
// drafts are never copied from our own output. Labels come from PDFium and
// are marked for checking. Every draft must be checked against the PDF in a
// viewer before it is moved into corpus/pdf/ground-truth/.
//
// Run from packages/shravya_extract (needs `pdftotext` on the PATH):
//   dart run tool/draft_ground_truth.dart
import 'dart:convert';
import 'dart:io';

import 'package:shravya_extract/shravya_extract.dart';

const _corpus = '../../corpus/pdf';

Future<void> main() async {
  final out = Directory('$_corpus/ground-truth/drafts')
    ..createSync(recursive: true);
  final pdfs =
      Directory(_corpus)
          .listSync()
          .whereType<File>()
          .where((f) => f.path.toLowerCase().endsWith('.pdf'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  for (final f in pdfs) {
    final name = f.uri.pathSegments.last;
    final base = name.substring(0, name.length - 4);
    if (File('$_corpus/ground-truth/$base.json').existsSync()) continue;

    final reader = PdfiumReader.open(f.path);
    final n = reader.pageCount;
    final pages = _pickPages(n);
    final entries = <Map<String, Object?>>[];
    for (final p in pages) {
      final r = await Process.run('pdftotext', [
        '-f', '$p', '-l', '$p', '-enc', 'UTF-8', f.path, '-', //
      ], stdoutEncoding: utf8);
      if (r.exitCode != 0) {
        stderr.writeln('pdftotext failed on $name page $p: ${r.stderr}');
        continue;
      }
      entries.add({
        'page': p,
        'label': reader.pageLabel(p - 1),
        'labelSource': 'PDFium: check against the viewer',
        'columns': 1,
        'paragraphs': _paragraphs(r.stdout as String),
      });
    }
    reader.close();
    final draft = {
      'file': name,
      'status':
          'draft: check every page against the PDF, then remove this field',
      'category': '?',
      'script': 'latin',
      'pages': entries,
      'pageBreaks': <Object>[],
    };
    File('${out.path}/$base.json')
        .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(draft));
    stdout.writeln('Drafted $base.json (pages ${pages.join(', ')} of $n)');
  }
}

/// Three pages spread through the document, skipping page 1 (often a cover)
/// when there is room.
List<int> _pickPages(int n) {
  if (n <= 3) return [for (var i = 1; i <= n; i++) i];
  final picks = {
    for (final f in [0.2, 0.5, 0.8]) (n * f).round().clamp(2, n),
  }.toList()..sort();
  return picks;
}

/// Splits pdftotext output into paragraphs at blank lines and joins the
/// lines inside each one.
List<String> _paragraphs(String text) => text
    .replaceAll('\f', '\n\n')
    .split(RegExp(r'\n\s*\n'))
    .map((p) => p.replaceAll(RegExp(r'\s+'), ' ').trim())
    .where((p) => p.isNotEmpty)
    .toList();
