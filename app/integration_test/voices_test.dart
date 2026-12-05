// ST-12 F2: the phone's real voices. Run with tool/nord_voices_test.sh.
// Spec 6: the voice list opens in < 1 s; a sample starts in < 1 s. The raw
// voice list is reported, to keep as a test file.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/app.dart';
import 'package:shravya/src/theme/theme_choice.dart';
import 'package:shravya/src/voices/choose_voice.dart';
import 'package:shravya/src/voices/sample.dart';
import 'package:shravya/src/voices/saved_voice.dart';
import 'package:shravya/src/voices/voice_info.dart';
import 'package:shravya/src/voices/voice_list.dart';
import 'package:shravya/src/voices/voice_state.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the real voices: list, names, samples', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          themeChoiceStoreProvider.overrideWithValue(MemoryThemeChoiceStore()),
          defaultVoiceStoreProvider.overrideWithValue(
            MemoryDefaultVoiceStore(),
          ),
        ],
        child: const ShravyaApp(),
      ),
    );
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(
      tester.element(find.byType(ShravyaApp)),
    );

    // From tapping the tab to the first voice row on screen. The engine
    // starts here for the first time, as when the app opens.
    final open = Stopwatch()..start();
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Voices'),
      ),
    );
    await _until(tester, () => find.byType(VoiceRow).evaluate().isNotEmpty);
    open.stop();

    final list = c.read(voicesProvider).value!;
    final phone = c.read(phoneLocaleProvider);
    String label(VoiceInfo v) =>
        v.readableName ?? '${v.language} voice ${v.number}';

    // A sample: from the tap to the engine saying it started; null when it
    // didn't start, with what the sample state said in [outcomes].
    final outcomes = <String>[];
    Future<int?> sample(dynamic voice) async {
      final sw = Stopwatch()..start();
      unawaitedPlay(c, voice);
      try {
        await _until(
          tester,
          () => c.read(sampleProvider).of(voice) == SampleStatus.speaking,
          timeout: const Duration(seconds: 15),
        );
      } on TestFailure {
        outcomes.add('${voice.id}: ${c.read(sampleProvider).status?.name}');
        await c.read(sampleProvider.notifier).stop();
        return null;
      }
      outcomes.add('${voice.id}: started');
      sw.stop();
      // Let it speak a little, then stop.
      await _wait(tester, const Duration(seconds: 2));
      await c.read(sampleProvider.notifier).stop();
      await tester.pump();
      return sw.elapsedMilliseconds;
    }

    final en = chooseVoice(
      voices: list.voices,
      documentLanguage: 'en',
      phoneDefault: list.phoneDefault,
      phoneLocale: phone,
    ).voice;
    final hi = chooseVoice(
      voices: list.voices,
      documentLanguage: 'hi',
      phoneDefault: list.phoneDefault,
      phoneLocale: phone,
    );
    // Twice: the first sample also loads the voice.
    final enMs = en == null ? null : await sample(en);
    final enAgainMs = en == null ? null : await sample(en);
    final hiMs = hi.reason == ChoiceReason.language
        ? await sample(hi.voice)
        : null;

    final raw = await FlutterTts().getVoices as List;
    final result = {
      'phoneLocale': phone,
      'listOpenMs': open.elapsedMilliseconds,
      'engineVoices': raw.length,
      'installed': list.voices.length,
      'languages': {for (final v in list.voices) v.language}.length,
      'phoneDefault': list.phoneDefault?.id,
      'chosenEnglish': en == null ? null : '${label(en)} (${en.id})',
      'chosenHindi': hi.voice == null
          ? null
          : '${label(hi.voice!)} (${hi.voice!.id}, ${hi.reason.name})',
      'englishSampleMs': enMs,
      'englishAgainMs': enAgainMs,
      'sampleOutcomes': outcomes,
      'hindiSampleMs': hiMs,
      'rawVoices': [
        for (final v in raw)
          {for (final e in (v as Map).entries) '${e.key}': '${e.value}'},
      ],
    };
    binding.reportData = {'st12_f2': result};
    final summary = Map.of(result)..remove('rawVoices');
    debugPrint('ST-12 F2 $summary');
    // The limits are checked from the report, so it is always written.
    expect(open.elapsedMilliseconds, lessThan(1000), reason: 'list open');
  });
}

void unawaitedPlay(ProviderContainer c, dynamic voice) {
  c
      .read(sampleProvider.notifier)
      .play(
        voice,
        const SampleTexts(
          english: 'Hello. This is how your documents will sound.',
          hindi: 'नमस्ते। आपके दस्तावेज़ ऐसे सुनाई देंगे।',
        ),
      );
}

Future<void> _wait(WidgetTester tester, Duration d) async {
  final end = DateTime.now().add(d);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _until(
  WidgetTester tester,
  bool Function() done, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final end = DateTime.now().add(timeout);
  while (!done()) {
    if (DateTime.now().isAfter(end)) fail('timed out');
    await tester.pump(const Duration(milliseconds: 16));
  }
}
