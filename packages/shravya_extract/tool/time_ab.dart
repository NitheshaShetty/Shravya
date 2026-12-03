// Times PDF extraction for an A/B check between two versions on the same
// machine (ST-06 task F2). Run by the `pdf-timing` workflow, which copies
// this file into the older version too.
//
//   dart run tool/time_ab.dart <label> <file.pdf>...
//
// Each file is extracted 8 times in this process; the first run warms up and
// is dropped. Prints "<label>\t<file>\t<median ms of 7>".
import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract/shravya_extract.dart';

class _CountSink implements ExtractionSink {
  int blocks = 0;
  @override
  Future<void> addChunk(TextChunk c) async => blocks += c.blocks.length;
  @override
  Future<void> complete(Manifest m) async {}
  @override
  Future<void> abort() async {}
}

Future<void> main(List<String> args) async {
  final label = args.first;
  for (final path in args.skip(1)) {
    final times = <int>[];
    for (var i = 0; i < 8; i++) {
      final sw = Stopwatch()..start();
      await const PdfExtractor().extract(
        ExtractionInput(
          path: path,
          fileName: path.split('/').last,
          documentId: '00000000-0000-4000-8000-000000000000',
        ),
        _CountSink(),
      );
      if (i > 0) times.add(sw.elapsedMilliseconds);
    }
    times.sort();
    print('$label\t${path.split('/').last}\t${times[3]}');
  }
}
