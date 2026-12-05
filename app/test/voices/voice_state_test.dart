// The voices' state (ST-12 task B1).
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/voices/choose_voice.dart';
import 'package:shravya/src/voices/saved_voice.dart';
import 'package:shravya/src/voices/voice_info.dart';
import 'package:shravya/src/voices/voice_state.dart';

import '../import/fakes.dart';
import '../preview/sample.dart';
import 'fake_engine.dart';

final enIn = voice('en-in-x-ena-local', 'en-IN');
final enUs = voice('en-us-x-sfg-local', 'en-US');
final hiIn = voice('hi-in-x-hia-local', 'hi-IN');

SavedVoice saved(dynamic raw, String name) =>
    SavedVoice(id: raw.id, locale: raw.locale, name: name);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('voice_state_');
    await Directory('${tmp.path}/sample').create();
  });
  tearDown(() => tmp.delete(recursive: true));

  ProviderContainer container(
    FakeEngine engine, {
    String language = 'en',
    SavedVoice? defaultVoice,
  }) {
    final c = ProviderContainer(
      overrides: [
        voiceEngineProvider.overrideWithValue(engine),
        phoneLocaleProvider.overrideWithValue('en-IN'),
        defaultVoiceStoreProvider.overrideWithValue(
          MemoryDefaultVoiceStore(defaultVoice),
        ),
        importControllerProvider.overrideWith(
          () => FixedController(sampleReady(), []),
        ),
        importStoreProvider.overrideWithValue(ImportStore(tmp)),
        previewDocumentProvider.overrideWith(
          (ref) => sampleDoc(language: language),
        ),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  group('the voice list', () {
    test('named, with the phone default', () async {
      final c = container(FakeEngine([enIn, hiIn], defaultVoice: hiIn));
      final list = await c.read(voicesProvider.future);
      expect(list.voices.map((v) => v.language), [
        'English (India)',
        'Hindi (India)',
      ]);
      expect(list.phoneDefault, hiIn);
    });

    test('an engine error is an error state', () async {
      final engine = FakeEngine([])..listError = Exception('no engine');
      final c = container(engine);
      c.listen(voicesProvider, (_, _) {});
      await expectLater(c.read(voicesProvider.future), throwsException);
    });

    test('read again when the app comes back to the front', () async {
      final engine = FakeEngine([enIn]);
      final c = container(engine);
      c.listen(voicesProvider, (_, _) {});
      await c.read(voicesProvider.future);
      engine.list = [enIn, hiIn];
      final binding = TestWidgetsFlutterBinding.instance;
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        binding.handleAppLifecycleStateChanged(s);
      }
      await Future<void>.delayed(Duration.zero);
      expect(engine.listCalls, 2);
      expect(c.read(voicesProvider).value!.voices, hasLength(2));
    });
  });

  group('the default voice', () {
    test('starts from the store; choosing saves it', () async {
      final store = MemoryDefaultVoiceStore(saved(enIn, 'voice 1'));
      final c = ProviderContainer(
        overrides: [defaultVoiceStoreProvider.overrideWithValue(store)],
      );
      addTearDown(c.dispose);
      expect(c.read(defaultVoiceProvider)!.id, enIn.id);
      await c.read(defaultVoiceProvider.notifier).choose(saved(hiIn, 'Priya'));
      expect(c.read(defaultVoiceProvider)!.name, 'Priya');
      expect(store.saved!.id, hiIn.id);
    });
  });

  group('the document voice', () {
    test('automatic: the language, then the default when it fits', () async {
      var c = container(FakeEngine([enUs, enIn, hiIn]));
      var d = (await c.read(documentVoiceProvider.future))!;
      expect(
        (d.voice!.id, d.reason, d.own),
        (enIn.id, ChoiceReason.language, false),
      );

      c = container(
        FakeEngine([enUs, enIn, hiIn]),
        defaultVoice: saved(enUs, 'Sam'),
      );
      d = (await c.read(documentVoiceProvider.future))!;
      expect((d.voice!.id, d.reason), (enUs.id, ChoiceReason.defaultVoice));

      c = container(FakeEngine([enIn, hiIn]), language: 'hi');
      d = (await c.read(documentVoiceProvider.future))!;
      expect(d.voice!.id, hiIn.id);
    });

    test('its own voice: kept in voice.json, the default unchanged', () async {
      final store = MemoryDefaultVoiceStore();
      final c = ProviderContainer(
        overrides: [
          voiceEngineProvider.overrideWithValue(FakeEngine([enIn, enUs])),
          phoneLocaleProvider.overrideWithValue('en-IN'),
          defaultVoiceStoreProvider.overrideWithValue(store),
          importControllerProvider.overrideWith(
            () => FixedController(sampleReady(), []),
          ),
          importStoreProvider.overrideWithValue(ImportStore(tmp)),
          previewDocumentProvider.overrideWith((ref) => sampleDoc()),
        ],
      );
      addTearDown(c.dispose);
      c.listen(documentVoiceProvider, (_, _) {});
      await c.read(documentVoiceProvider.future);
      await c.read(ownVoiceProvider.notifier).choose(saved(enUs, 'Sam'));
      final d = (await c.read(documentVoiceProvider.future))!;
      expect((d.voice!.id, d.own), (enUs.id, true));
      expect(store.saved, isNull);
      final again = await ImportStore(tmp).folder('sample').readVoice();
      expect(again!.name, 'Sam');
    });

    test('no import folder to read: no voice of its own', () async {
      final c = ProviderContainer(
        overrides: [
          voiceEngineProvider.overrideWithValue(FakeEngine([enIn])),
          phoneLocaleProvider.overrideWithValue('en-IN'),
          importControllerProvider.overrideWith(
            () => FixedController(sampleReady(), []),
          ),
          previewDocumentProvider.overrideWith((ref) => sampleDoc()),
        ],
      );
      addTearDown(c.dispose);
      final d = (await c.read(documentVoiceProvider.future))!;
      expect((d.voice!.id, d.own), (enIn.id, false));
    });

    test('a missing own voice: reported, the automatic choice used', () {
      final d = documentVoice(
        list: VoiceList(nameVoices([enIn, hiIn])),
        language: 'en',
        own: saved(enUs, 'Sam'),
        phoneLocale: 'en-IN',
      );
      expect((d.voice!.id, d.own, d.missing!.name), (enIn.id, false, 'Sam'));
    });

    test(
      'a missing default voice is reported when it would have been used',
      () {
        final list = VoiceList(nameVoices([enIn, hiIn]));
        final gone = saved(enUs, 'Sam');
        expect(
          documentVoice(list: list, language: 'en', defaultVoice: gone).missing,
          gone,
        );
        expect(
          documentVoice(list: list, language: 'hi', defaultVoice: gone).missing,
          isNull,
        );
      },
    );

    test('no voice for the language, and no voices at all', () {
      var d = documentVoice(
        list: VoiceList(nameVoices([enIn])),
        language: 'ta',
        phoneLocale: 'en-IN',
      );
      expect((d.voice!.id, d.reason), (enIn.id, ChoiceReason.noLanguageVoice));
      d = documentVoice(list: const VoiceList([]), language: 'en');
      expect((d.voice, d.reason), (null, ChoiceReason.none));
    });
  });

  test('the Voices tab: a missing default and what is used instead', () {
    final list = VoiceList(nameVoices([enUs, enIn]));
    final m = missingDefault(
      list: list,
      defaultVoice: saved(hiIn, 'Priya'),
      phoneLocale: 'en-IN',
    )!;
    expect((m.saved.name, m.instead!.id), ('Priya', enIn.id));
    expect(missingDefault(list: list, defaultVoice: saved(enIn, 'x')), isNull);
    expect(missingDefault(list: list), isNull);
  });
}
