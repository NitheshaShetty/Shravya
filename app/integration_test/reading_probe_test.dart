// ST-13 B3: an early check of the real engine's queue. Run with
// tool/nord_reading_probe.sh. Queues 20 chunks as the reading controller
// will (3 ahead, one more on each Done) and logs the gap between each Done
// and the next Started, and the word events per chunk.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shravya/src/reading/speech_chunk.dart';
import 'package:shravya/src/reading/speed.dart';
import 'package:shravya/src/voices/choose_voice.dart';
import 'package:shravya/src/voices/voice_engine.dart';
import 'package:shravya/src/voices/voice_info.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

String _filler(int n) =>
    'Paragraph $n of the sample text. It talks about the product plan, the '
    'people who use it and what changes in the third quarter of the year.';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the real engine: queue, gaps and words', (tester) async {
    final engine = FlutterTtsEngine();
    final voices = nameVoices(await engine.voices());
    final voice = chooseVoice(
      voices: voices,
      documentLanguage: 'en',
      phoneDefault: await engine.phoneDefault(),
      phoneLocale: 'en-IN',
    ).voice!;

    final chunks = chunkBlocks([
      for (var i = 1; i <= 20; i++)
        Block(
          id: 'p1-b$i',
          kind: BlockKind.paragraph,
          text: _filler(i),
          page: 1,
          section: null,
          role: BlockRole.body,
          continues: false,
        ),
    ]);
    expect(chunks, hasLength(20));

    final clock = Stopwatch()..start();
    final gaps = <int>[];
    final words = List.filled(chunks.length, 0);
    final mismatched = <String>[];
    var queued = 0;
    var speaking = -1;
    var doneAt = -1;
    int? firstStart;
    final failures = <String>[];
    final finished = Completer<void>();

    Future<void> queueNext() async {
      if (queued < chunks.length) await engine.enqueue(chunks[queued++].text);
    }

    final sub = engine.speech.listen((e) async {
      switch (e) {
        case SpeechStarted():
          speaking++;
          firstStart ??= clock.elapsedMilliseconds;
          if (doneAt >= 0) gaps.add(clock.elapsedMilliseconds - doneAt);
        case SpeechWord(:final text):
          if (speaking >= 0 && speaking < chunks.length) {
            words[speaking]++;
            if (text != chunks[speaking].text) mismatched.add('$speaking');
          }
        case SpeechDone():
          doneAt = clock.elapsedMilliseconds;
          if (speaking == chunks.length - 1) {
            finished.complete();
          } else {
            await queueNext();
          }
        case SpeechCancelled():
          break;
        case SpeechFailed(:final network):
          failures.add('failed${network ? ' (network)' : ''}');
          if (!finished.isCompleted) finished.complete();
      }
    });

    await engine.prepare(voice.raw, engineRate(1.0));
    final started = clock.elapsedMilliseconds;
    for (var i = 0; i < 3; i++) {
      await queueNext();
    }
    await tester.runAsync(
      () => finished.future.timeout(const Duration(minutes: 6)),
    );
    await sub.cancel();
    await engine.stop();

    final sorted = [...gaps]..sort();
    final result = {
      'voice': voice.id,
      'chunks': chunks.length,
      'firstWordMs': firstStart == null ? null : firstStart! - started,
      'gapsMs': gaps,
      'gapMaxMs': sorted.isEmpty ? null : sorted.last,
      'gapMedianMs': sorted.isEmpty ? null : sorted[sorted.length ~/ 2],
      'wordsPerChunk': words,
      'wordTextMismatches': mismatched,
      'failures': failures,
    };
    binding.reportData = {'st13_b3': result};
    // ignore: avoid_print
    print('ST-13 B3 $result');
    expect(failures, isEmpty);
    expect(gaps, hasLength(chunks.length - 1));
  });
}
