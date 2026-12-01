import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:test/test.dart';

import 'package:shravya_extract_core/testing.dart';

void main() {
  late IsolateExtractor runner;
  setUp(() => runner = IsolateExtractor(fakeFactory));
  tearDown(() => runner.close());

  test(
    'chunks arrive in order, then complete; output is a valid map',
    () async {
      final sink = RecordingSink();
      final result = await runner.extract(fakeInput('pages=45'), sink);
      expect(sink.events, ['chunk 1', 'chunk 2', 'chunk 3', 'complete']);
      expect(result.manifest.pageCount, 45);
      expect(validateDocument(sink.manifest!, sink.chunks), isEmpty);
    },
  );

  test('progress runs from page 1 to N', () async {
    final seen = <int>[];
    await runner.extract(
      fakeInput('pages=7'),
      RecordingSink(),
      onProgress: (p) => seen.add(p.page),
    );
    expect(seen, [1, 2, 3, 4, 5, 6, 7]);
  });

  test('an error aborts the sink and surfaces the code', () async {
    final sink = RecordingSink();
    await expectLater(
      runner.extract(fakeInput('pages=45;failAt=30'), sink),
      throwsA(
        isA<ExtractionException>().having(
          (e) => e.code,
          'code',
          ExtractionErrors.corrupted,
        ),
      ),
    );
    expect(sink.events, ['chunk 1', 'abort']);
  });

  test('cancel stops within 1 s, aborts, and never completes', () async {
    final sink = RecordingSink();
    final cancel = CancelToken();
    final run = runner.extract(
      fakeInput('pages=1000;delayMs=5'),
      sink,
      cancel: cancel,
    );
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final sw = Stopwatch()..start();
    cancel.cancel();
    await expectLater(
      run,
      throwsA(
        isA<ExtractionException>().having(
          (e) => e.code,
          'code',
          ExtractionErrors.cancelled,
        ),
      ),
    );
    expect(sw.elapsed, lessThan(const Duration(seconds: 1)));
    expect(sink.events.last, 'abort');
    expect(sink.events, isNot(contains('complete')));
  });

  test('a job cancelled before it starts never runs', () async {
    final sink = RecordingSink();
    final cancel = CancelToken()..cancel();
    await expectLater(
      runner.extract(fakeInput('pages=3'), sink, cancel: cancel),
      throwsA(isA<ExtractionException>()),
    );
    expect(sink.events, ['abort']);
  });

  test('jobs run one at a time, in the order they were started', () async {
    final order = <String>[];
    final a = runner.extract(
      fakeInput('pages=20;delayMs=2'),
      RecordingSink(),
      onProgress: (p) => order.add('a${p.page}'),
    );
    final b = runner.extract(
      fakeInput('pages=20;delayMs=2'),
      RecordingSink(),
      onProgress: (p) => order.add('b${p.page}'),
    );
    await Future.wait([a, b]);
    expect(order.indexOf('b1'), greaterThan(order.indexOf('a20')));
  });

  test('a failed job does not block the next one', () async {
    final failed = runner.extract(
      fakeInput('pages=5;failAt=2'),
      RecordingSink(),
    );
    final next = runner.extract(fakeInput('pages=3'), RecordingSink());
    await expectLater(failed, throwsA(isA<ExtractionException>()));
    expect((await next).manifest.pageCount, 3);
  });
}
