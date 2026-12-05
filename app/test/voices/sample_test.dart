// Hearing a voice (ST-12 task B2).
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_document.dart';
import 'package:shravya/src/voices/sample.dart';
import 'package:shravya/src/voices/voice_engine.dart';
import 'package:shravya/src/voices/voice_info.dart';
import 'package:shravya/src/voices/voice_state.dart';

import '../import/fakes.dart';
import '../preview/sample.dart';
import 'fake_engine.dart';

const texts = SampleTexts(english: 'Hello.', hindi: 'नमस्ते।');

final voices = nameVoices([
  voice('en-in-x-ena-local', 'en-IN'),
  voice('hi-in-x-hia-local', 'hi-IN'),
  voice('ta-in-x-tag-local', 'ta-IN'),
  voice('en-in-x-enc-network', 'en-IN', needsInternet: true),
]);
final en = voices[0], hi = voices[1], ta = voices[2], net = voices[3];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  (ProviderContainer, FakeEngine) setUpWith({
    bool autoStart = true,
    PreviewDocument? doc,
  }) {
    final engine = FakeEngine(
      voices.map((v) => v.raw).toList(),
      autoStart: autoStart,
    );
    final c = ProviderContainer(
      overrides: [
        voiceEngineProvider.overrideWithValue(engine),
        sampleTimeoutProvider.overrideWithValue(
          const Duration(milliseconds: 50),
        ),
        importControllerProvider.overrideWith(
          () => FixedController(sampleReady(), []),
        ),
        previewDocumentProvider.overrideWith((ref) => doc),
      ],
    );
    addTearDown(c.dispose);
    c.listen(sampleProvider, (_, _) {});
    return (c, engine);
  }

  test('the sentences: English, Hindi, the document, else English', () {
    expect(sampleText('en-IN', texts), 'Hello.');
    expect(sampleText('hi-IN', texts), 'नमस्ते।');
    expect(
      sampleText('ta-IN', texts, documentLanguage: 'ta', documentSentence: 'x'),
      'x',
    );
    expect(
      sampleText('ta-IN', texts, documentLanguage: 'en', documentSentence: 'x'),
      'Hello.',
    );
    expect(sampleText('ta-IN', texts), 'Hello.');
  });

  test("the document's first sentence", () async {
    final s = await firstSentence(sampleDoc());
    expect(s, 'This spec covers the plan for the third quarter.');
  });

  test(
    'the right voice and text reach the engine; started, then done',
    () async {
      final (c, engine) = setUpWith();
      final sample = c.read(sampleProvider.notifier);
      await sample.play(hi, texts);
      expect(engine.spoken.single.$1.id, hi.id);
      expect(engine.spoken.single.$2, 'नमस्ते।');
      await Future<void>.delayed(Duration.zero);
      expect(c.read(sampleProvider).of(hi), SampleStatus.speaking);
      engine.emit(const SampleDone());
      await Future<void>.delayed(Duration.zero);
      expect(c.read(sampleProvider).of(hi), isNull);
    },
  );

  test('a Tamil voice reads the Tamil document', () async {
    final (c, engine) = setUpWith(doc: sampleDoc(language: 'ta'));
    await c.read(sampleProvider.notifier).play(ta, texts);
    expect(engine.spoken.single.$2, startsWith('This spec covers'));
  });

  test(
    'a second sample replaces the first; the old "done" is ignored',
    () async {
      final (c, engine) = setUpWith(autoStart: false);
      final sample = c.read(sampleProvider.notifier);
      await sample.play(en, texts);
      engine.emit(const SampleStarted());
      await Future<void>.delayed(Duration.zero);
      await sample.play(hi, texts);
      // Stopping the first sample is reported as done: hi is still starting.
      engine.emit(const SampleDone());
      await Future<void>.delayed(Duration.zero);
      expect(c.read(sampleProvider).of(en), isNull);
      expect(c.read(sampleProvider).of(hi), SampleStatus.starting);
      expect(engine.spoken.map((s) => s.$1.id), [en.id, hi.id]);
    },
  );

  test('tapping the playing voice again stops it', () async {
    final (c, engine) = setUpWith();
    final sample = c.read(sampleProvider.notifier);
    await sample.play(en, texts);
    await Future<void>.delayed(Duration.zero);
    await sample.play(en, texts);
    expect(engine.stops, 1);
    expect(c.read(sampleProvider).id, isNull);
    expect(engine.spoken, hasLength(1));
  });

  test('a sample that does not start fails', () async {
    final (c, engine) = setUpWith(autoStart: false);
    await c.read(sampleProvider.notifier).play(en, texts);
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(c.read(sampleProvider).of(en), SampleStatus.failed);
    expect(engine.stops, 1);
  });

  test('network errors, from the engine or a voice that needs it', () async {
    var (c, engine) = setUpWith(autoStart: false);
    await c.read(sampleProvider.notifier).play(en, texts);
    engine.emit(const SampleFailed(network: true));
    await Future<void>.delayed(Duration.zero);
    expect(c.read(sampleProvider).of(en), SampleStatus.networkFailed);

    (c, engine) = setUpWith(autoStart: false);
    await c.read(sampleProvider.notifier).play(net, texts);
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(c.read(sampleProvider).of(net), SampleStatus.networkFailed);

    (c, engine) = setUpWith(autoStart: false);
    await c.read(sampleProvider.notifier).play(en, texts);
    engine.emit(const SampleFailed());
    await Future<void>.delayed(Duration.zero);
    expect(c.read(sampleProvider).of(en), SampleStatus.failed);
  });

  test('going to the background stops it', () async {
    final (c, engine) = setUpWith();
    await c.read(sampleProvider.notifier).play(en, texts);
    await Future<void>.delayed(Duration.zero);
    final binding = TestWidgetsFlutterBinding.instance;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(sampleProvider).id, isNull);
    expect(engine.stops, 1);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });
}
