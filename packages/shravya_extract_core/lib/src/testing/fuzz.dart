// The fuzz check (ST-07 spec 4.5, plan 4.7): damaged copies of real files
// through the background isolate, each within a time limit.
import 'dart:async';
import 'dart:io';

import '../extractor.dart';
import '../isolate_runner.dart';
import 'broken_files.dart';
import 'fake_extractor.dart' show RecordingSink;

/// What [runFuzz] found.
class FuzzReport {
  FuzzReport(this.outcomes, this.failures);

  /// How many copies ended each way: `ok` or an error code.
  final Map<String, int> outcomes;

  /// One line per copy that crashed, hung or ended as `extract.internal`,
  /// with the seed and copy number to replay it ([fuzzCopy]).
  final List<String> failures;

  @override
  String toString() =>
      'outcomes: $outcomes${failures.isEmpty ? '' : '\n${failures.join('\n')}'}';
}

/// Runs [count] damaged copies, made in turn from each of [files], through
/// an [IsolateExtractor] built by [factory] (a top-level function).
///
/// Copy `k` is `fuzzCopy(files[k % files.length], seed: seed, copy: k)`.
/// A copy passes when it ends in success or in a code from
/// [ExtractionErrors.all] other than `extract.internal`, within [limit].
/// After a hang the isolate is killed and a new one started.
Future<FuzzReport> runFuzz({
  required ExtractorFactory factory,
  required List<String> files,
  required int seed,
  int count = 200,
  Duration limit = const Duration(seconds: 10),
}) async {
  final sources = [for (final f in files) File(f).readAsBytesSync()];
  final tmp = Directory.systemTemp.createTempSync('shravya_fuzz_');
  final outcomes = <String, int>{};
  final failures = <String>[];
  var runner = IsolateExtractor(factory);
  try {
    for (var k = 0; k < count; k++) {
      final which = k % files.length;
      final name = files[which].split(RegExp(r'[\\/]')).last;
      final path = '${tmp.path}/$k-$name';
      File(path)
          .writeAsBytesSync(fuzzCopy(sources[which], seed: seed, copy: k));
      String outcome;
      String? detail;
      try {
        await runner
            .extract(
              ExtractionInput(
                path: path,
                fileName: name,
                documentId: '3a7b9c1d-2e4f-4a6b-8c0d-1e2f3a4b5c6d',
              ),
              RecordingSink(),
              options: const ExtractionOptions(validateOutput: true),
            )
            .timeout(limit);
        outcome = 'ok';
      } on TimeoutException {
        outcome = 'hang';
        await runner.close();
        runner = IsolateExtractor(factory);
      } on ExtractionException catch (e) {
        outcome = e.code;
        detail = e.detail.split('\n').first;
      } catch (e) {
        outcome = 'crash: $e';
      }
      outcomes.update(outcome, (n) => n + 1, ifAbsent: () => 1);
      final known =
          outcome == 'ok' ||
          (ExtractionErrors.all.contains(outcome) &&
              outcome != ExtractionErrors.internal);
      if (!known) {
        failures.add(
          'seed $seed copy $k ($name): $outcome'
          '${detail == null ? '' : ' ($detail)'}',
        );
      }
      try {
        File(path).deleteSync();
      } on FileSystemException {
        // Still open: the extractor did not close the file (Windows).
        failures.add('seed $seed copy $k ($name): $outcome, file left open');
      }
    }
  } finally {
    await runner.close();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Reported above, copy by copy.
    }
  }
  return FuzzReport(outcomes, failures);
}
