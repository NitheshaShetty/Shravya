// Extraction benchmark (ST-02 and ST-03, tasks G1 to G3).
//
// Runs the real PDF and DOCX extractors, each in its background isolate, on
// bundled files in a release build, and measures for each file (median of 3
// runs):
// - time until the first 20-page chunk is ready (spec 4.6: <= 2 s);
// - total time (120 pages: PDF <= 15 s, DOCX <= 10 s);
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

void main() => runApp(const BenchApp());

/// Created inside the worker isolate, so it must be top level.
Extractor pdfFactory() => const PdfExtractor();

/// Created inside the worker isolate, so it must be top level.
Extractor docxFactory() => const DocxExtractor();

/// The format of a bench file, from its extension.
String formatOf(String name) => name.endsWith('.docx') ? 'docx' : 'pdf';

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
    };
    try {
      // Warm up: start each isolate (and load PDFium) before timing anything.
      for (final format in runners.keys) {
        setState(() => _status = 'Warming up ($format)...');
        final first = benchFiles.firstWhere((f) => formatOf(f) == format);
        await _runOnce(runners[format]!, await _copyAsset(first));
      }
      for (final name in benchFiles) {
        final runner = runners[formatOf(name)]!;
        final path = await _copyAsset(name);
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
