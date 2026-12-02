// Extraction benchmark (ST-02 and ST-03 tasks G1 to G3, ST-04 task H).
//
// Runs the real PDF, DOCX and TXT extractors, each in its background isolate, on
// bundled files in a release build, and measures for each file (median of 3
// runs):
// - time until the first 20-page chunk is ready (spec 4.6: <= 2 s);
// - total time (120 pages: PDF <= 15 s, DOCX <= 10 s; TXT: 500,000 words
//   <= 10 s, first chunk <= 1 s);
// - peak extra memory while extracting, sampled every 100 ms (<= 150 MB).
//
// Results are shown on screen and printed to the log as one JSON line
// starting with SHRAVYA_BENCH, so they can be read with `adb logcat`.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract/shravya_extract.dart';
import 'package:shravya_extract_docx/shravya_extract_docx.dart';
import 'package:shravya_extract_txt/shravya_extract_txt.dart';

void main() => runApp(const BenchApp());

/// Created inside the worker isolate, so it must be top level.
Extractor pdfFactory() => const PdfExtractor();

/// Created inside the worker isolate, so it must be top level.
Extractor docxFactory() => const DocxExtractor();

/// Created inside the worker isolate, so it must be top level.
Extractor txtFactory() => const TxtExtractor();

/// The format of a bench file, from its extension.
String formatOf(String name) => name.endsWith('.docx')
    ? 'docx'
    : name.endsWith('.txt')
    ? 'txt'
    : 'pdf';

/// TXT files made on the phone at the start of a run, not bundled (ST-04
/// task H): a 500,000-word file (ST-01's largest document), and a 49 MB
/// file just under the 50 MB limit, to time pass 1 on the biggest file.
const generatedFiles = {
  'generated-500k-words.txt': 500000,
  'generated-49mb.txt': null,
};

/// The first file of each format is also used to warm up its isolate.
const benchFiles = [
  'fixture-120-pages.pdf',
  'acl-n19-1423-bert.pdf',
  'irs-p17-federal-income-tax.pdf',
  'usgs-mineral-commodity-summaries-2024.pdf',
  'nasa-systems-engineering-handbook.pdf',
  'libreoffice-7.4-getting-started.pdf',
  'fixture-120-pages.docx',
  'LA_Self_Assessment_Tool.docx',
  'Climate_Change_Agreements_Operations_Manual__Target_Periods_1_to_6_.docx',
  'work-capability-assessment-handbook-for-healthcare-professionals.docx',
  'generated-500k-words.txt',
  'pg2701.txt',
  'generated-49mb.txt',
];
const runsPerFile = 3;

class BenchApp extends StatelessWidget {
  const BenchApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Shravya extract bench',
    theme: ThemeData(colorSchemeSeed: const Color(0xFF3D3BB8)),
    home: const BenchPage(),
  );
}

/// Counts chunks and notes when the first one arrives.
class _TimingSink implements ExtractionSink {
  _TimingSink(this.clock);
  final Stopwatch clock;
  Duration? firstChunk;
  int chunks = 0;

  @override
  Future<void> addChunk(TextChunk chunk) async {
    firstChunk ??= clock.elapsed;
    chunks++;
  }

  @override
  Future<void> complete(Manifest manifest) async {}

  @override
  Future<void> abort() async {}
}

class RunResult {
  RunResult(this.firstChunkMs, this.totalMs, this.peakGrowthMb, this.pages);
  final int firstChunkMs;
  final int totalMs;
  final double peakGrowthMb;
  final int pages;
}

class FileResult {
  FileResult(this.name, this.runs);
  final String name;
  final List<RunResult> runs;

  int _median(List<int> v) => (List.of(v)..sort())[v.length ~/ 2];
  int get pages => runs.first.pages;
  int get firstChunkMs => _median(runs.map((r) => r.firstChunkMs).toList());
  int get totalMs => _median(runs.map((r) => r.totalMs).toList());
  double get peakGrowthMb =>
      runs.map((r) => r.peakGrowthMb).reduce((a, b) => a > b ? a : b);

  String get format => formatOf(name);

  Map<String, Object> toJson() => {
    'file': name,
    'format': format,
    'pages': pages,
    'firstChunkMsMedian': firstChunkMs,
    'totalMsMedian': totalMs,
    'peakRssGrowthMbMax': double.parse(peakGrowthMb.toStringAsFixed(1)),
    'runs': [
      for (final r in runs)
        {
          'firstChunkMs': r.firstChunkMs,
          'totalMs': r.totalMs,
          'peakRssGrowthMb': double.parse(r.peakGrowthMb.toStringAsFixed(1)),
        },
    ],
  };
}

class BenchPage extends StatefulWidget {
  const BenchPage({super.key});

  @override
  State<BenchPage> createState() => _BenchPageState();
}

class _BenchPageState extends State<BenchPage> {
  final List<FileResult> _results = [];
  String _status =
      'Press Run to benchmark ${benchFiles.length} files '
      '($runsPerFile runs each).';
  bool _busy = false;

  Future<String> _copyAsset(String name) async {
    final bytes = await rootBundle.load('assets/bench/$name');
    final file = File('${Directory.systemTemp.path}/$name');
    await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
    return file.path;
  }

  /// The bundled file copied out, or a generated file written once.
  Future<String> _pathFor(String name) async {
    if (!generatedFiles.containsKey(name)) return _copyAsset(name);
    final file = File('${Directory.systemTemp.path}/$name');
    if (await file.exists()) return file.path;
    setState(() => _status = 'Writing $name...');
    final words = generatedFiles[name];
    const maxBytes = 49 * 1024 * 1024;
    const sentences = [
      'The river ran quietly past the old mill and into the town.',
      'Nobody in the village could remember a winter as long as that one.',
      'She folded the letter twice, put it in her coat, and walked on.',
      'By evening the rain had stopped, and the lamps were lit one by one.',
      'He said the bridge would hold, though nobody quite believed him.',
    ];
    final out = file.openWrite();
    var written = 0, bytes = 0, i = 0;
    while (words == null ? bytes < maxBytes - 200 : written < words) {
      final s = sentences[i % sentences.length];
      final text = i % 5 == 4 ? '$s\n\n' : '$s ';
      out.write(text);
      bytes += text.length;
      written += s.split(' ').length;
      i++;
    }
    await out.close();
    return file.path;
  }

  Future<RunResult> _runOnce(IsolateExtractor runner, String path) async {
    final base = ProcessInfo.currentRss;
    var peak = base;
    final sampler = Timer.periodic(const Duration(milliseconds: 100), (_) {
      final rss = ProcessInfo.currentRss;
      if (rss > peak) peak = rss;
    });
    final clock = Stopwatch()..start();
    final sink = _TimingSink(clock);
    final result = await runner.extract(
      ExtractionInput(
        path: path,
        fileName: path.split('/').last,
        documentId: '00000000-0000-4000-8000-000000000000',
      ),
      sink,
      // The 49 MB file has about 20,000 virtual pages: past the usual 2,000.
      options: const ExtractionOptions(maxPages: 30000),
    );
    clock.stop();
    sampler.cancel();
    final last = ProcessInfo.currentRss;
    if (last > peak) peak = last;
    return RunResult(
      (sink.firstChunk ?? clock.elapsed).inMilliseconds,
      clock.elapsedMilliseconds,
      (peak - base) / (1024 * 1024),
      result.manifest.pageCount,
    );
  }

  Future<void> _run() async {
    setState(() {
      _busy = true;
      _results.clear();
    });
    final runners = {
      'pdf': IsolateExtractor(pdfFactory),
      'docx': IsolateExtractor(docxFactory),
      'txt': IsolateExtractor(txtFactory),
    };
    try {
      // Warm up: start each isolate (and load PDFium) before timing anything.
      for (final format in runners.keys) {
        setState(() => _status = 'Warming up ($format)...');
        final first = benchFiles.firstWhere((f) => formatOf(f) == format);
        await _runOnce(runners[format]!, await _pathFor(first));
      }
      for (final name in benchFiles) {
        final runner = runners[formatOf(name)]!;
        final path = await _pathFor(name);
        final runs = <RunResult>[];
        for (var i = 1; i <= runsPerFile; i++) {
          setState(() => _status = '$name: run $i of $runsPerFile');
          runs.add(await _runOnce(runner, path));
        }
        setState(() => _results.add(FileResult(name, runs)));
      }
      final report = {
        'extractors': {
          'pdf': '$pdfExtractorName $pdfExtractorVersion',
          'docx': '$docxExtractorName $docxExtractorVersion',
          'txt': '$txtExtractorName $txtExtractorVersion',
        },
        'platform': Platform.operatingSystem,
        'osVersion': Platform.operatingSystemVersion,
        'cpus': Platform.numberOfProcessors,
        'files': [for (final r in _results) r.toJson()],
      };
      // One line, so `adb logcat` can find it.
      debugPrint('SHRAVYA_BENCH ${jsonEncode(report)}');
      setState(() => _status = 'Done. Results printed to the log.');
    } catch (e, st) {
      setState(() => _status = 'FAILED: $e\n$st');
    } finally {
      for (final runner in runners.values) {
        await runner.close();
      }
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Shravya extract bench')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(_status, style: const TextStyle(fontSize: 15)),
        const SizedBox(height: 12),
        for (final r in _results)
          Card(
            child: ListTile(
              title: Text(
                '${r.format.toUpperCase()} · ${r.name} (${r.pages} pages)',
              ),
              subtitle: Text(
                'First chunk ${r.firstChunkMs} ms · total ${r.totalMs} ms · '
                'peak +${r.peakGrowthMb.toStringAsFixed(1)} MB',
              ),
            ),
          ),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _busy ? null : _run,
      icon: _busy
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.play_arrow),
      label: const Text('Run'),
    ),
  );
}
