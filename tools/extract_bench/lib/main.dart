// ST-02 spike bench (tasks A4, A5): extract a bundled PDF with PDFium in a
// background isolate and show what came back and how long it took.
import 'dart:io';
import 'dart:isolate';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shravya_extract/shravya_extract.dart';

void main() => runApp(const BenchApp());

class BenchApp extends StatelessWidget {
  const BenchApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Shravya extract bench',
    theme: ThemeData(colorSchemeSeed: const Color(0xFF3D3BB8)),
    home: const BenchPage(),
  );
}

/// What the background isolate sends back.
class SpikeResult {
  SpikeResult(this.pageCount, this.firstPageText, this.openMs, this.textMs);
  final int pageCount;
  final String firstPageText;
  final int openMs;
  final int textMs;
}

/// Runs in a background isolate: PDFium never touches the UI thread.
SpikeResult extractSpike(String path) {
  final sw = Stopwatch()..start();
  final reader = PdfiumReader.open(path);
  final openMs = sw.elapsedMilliseconds;
  try {
    var first = '';
    for (var i = 0; i < reader.pageCount; i++) {
      final t = reader.text(i);
      if (i == 0) first = t;
    }
    return SpikeResult(
      reader.pageCount,
      first,
      openMs,
      sw.elapsedMilliseconds - openMs,
    );
  } finally {
    reader.close();
  }
}

/// Starts the isolate from top level, so the closure captures only [path].
/// A closure created inside the State would capture the widget tree, which
/// can't be sent to another isolate.
Future<SpikeResult> runSpikeInBackground(String path) =>
    Isolate.run(() => extractSpike(path));

class BenchPage extends StatefulWidget {
  const BenchPage({super.key});

  @override
  State<BenchPage> createState() => _BenchPageState();
}

class _BenchPageState extends State<BenchPage> {
  String _status = 'Press the button to extract the bundled 20-page PDF.';
  bool _busy = false;

  Future<void> _run() async {
    setState(() {
      _busy = true;
      _status = 'Extracting in a background isolate...';
    });
    try {
      final bytes = await rootBundle.load('assets/sample-20-pages.pdf');
      final file = File('${Directory.systemTemp.path}/sample-20-pages.pdf');
      await file.writeAsBytes(bytes.buffer.asUint8List());
      final total = Stopwatch()..start();
      final r = await runSpikeInBackground(file.path);
      total.stop();
      setState(() {
        _status =
            'Pages: ${r.pageCount}\n'
            'Open: ${r.openMs} ms, text of all pages: ${r.textMs} ms\n'
            'Total including isolate start: ${total.elapsedMilliseconds} ms\n'
            'Platform: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}\n\n'
            'Page 1 text:\n${r.firstPageText}';
      });
    } catch (e, st) {
      setState(() => _status = 'FAILED: $e\n\n$st');
    } finally {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Shravya extract bench')),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: SelectableText(_status, style: const TextStyle(fontSize: 15)),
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
      label: const Text('Extract'),
    ),
  );
}
