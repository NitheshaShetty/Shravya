// The preview's voice row and "Change" (ST-12 task D2).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/start_from/start_from_card.dart';
import 'package:shravya/src/voices/get_voices.dart';
import 'package:shravya/src/voices/saved_voice.dart';
import 'package:shravya/src/voices/voice_list.dart';

import '../helpers.dart';
import '../import/fakes.dart';
import '../preview/sample.dart';
import 'fake_engine.dart';

final enCode = voice('en-in-x-ena-local', 'en-IN', quality: 'very high');
// Both English voices are high quality: the tie goes to the id, 'Aditi'.
final aditi = voice('Aditi', 'en-IN', name: 'Aditi', quality: 'very high');
final lekha = voice('Lekha', 'hi-IN', name: 'Lekha', quality: 'enhanced');

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('document_voice_');
    await Directory('${tmp.path}/sample').create();
  });
  tearDown(() async {
    try {
      await tmp.delete(recursive: true);
    } on FileSystemException {
      // Windows: a write started in fake time may still hold a file.
    }
  });

  ImportFolder folder() => ImportStore(tmp).folder('sample');

  /// Lets real file reads and writes finish (widget tests run in fake time),
  /// then draws the result.
  /// A file read takes several steps, each waiting for a pump.
  Future<void> files(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<FakeEngine> open(
    WidgetTester tester, {
    String language = 'en',
    List<dynamic>? voices,
    DefaultVoiceStore? store,
    List<Object> overrides = const [],
  }) async {
    final engine = FakeEngine((voices ?? [enCode, aditi, lekha]).cast());
    setPhone(tester, size: const Size(390, 1400));
    await pumpApp(
      tester,
      engine: engine,
      voiceStore: store,
      overrides: [
        ...fixedImport(sampleReady(), []),
        importStoreProvider.overrideWithValue(ImportStore(tmp)),
        previewDocumentProvider.overrideWith(
          (ref) => sampleDoc(language: language),
        ),
        cardPauseProvider.overrideWithValue(Duration.zero),
        ...overrides.cast(),
      ],
    );
    GoRouterHelper(tester.element(find.byType(NavigationBar)))
        .go('/home/preview');
    await tester.pumpAndSettle();
    await files(tester);
    return engine;
  }

  testWidgets('the row names the automatic voice', (tester) async {
    await open(tester);
    expect(find.text('Aditi · English (India) · 1x'), findsOneWidget);
    expect(find.text('Change'), findsOneWidget);
  });

  testWidgets('a Hindi document gets a Hindi voice', (tester) async {
    await open(tester, language: 'hi');
    expect(find.text('Lekha · Hindi (India) · 1x'), findsOneWidget);
  });

  testWidgets('Change: the document language, choose, back; default kept', (
    tester,
  ) async {
    final store = MemoryDefaultVoiceStore();
    await open(tester, store: store);
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    expect(find.text('Voice for this document'), findsOneWidget);
    // Filtered to the document's language, with the phone's region.
    expect(find.byType(VoiceRow), findsNWidgets(2));
    expect(
      find.text('English (India) · This document · High quality'),
      findsOneWidget,
    );
    await tester.tap(find.text('English (India) voice 1'));
    await tester.pumpAndSettle();
    await files(tester);
    expect(find.text('Voice for this document'), findsNothing);
    expect(find.text('English (India) voice 1 · 1x'), findsOneWidget);
    expect(store.saved, isNull);
    final kept = await tester.runAsync(() => folder().readVoice());
    expect(kept!.id, 'en-in-x-ena-local');
    expect(kept.name, 'English (India) voice 1');
  });

  testWidgets('ST-26: Change ends with Get more voices', (tester) async {
    var opened = 0;
    await open(
      tester,
      overrides: [getVoicesProvider.overrideWithValue(() async => opened++)],
    );
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Get more voices'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text("Don't see your language?"), findsOneWidget);
    await tester.tap(find.text('Get more voices'));
    expect(opened, 1);
  });

  testWidgets('leaving Change stops the sample', (tester) async {
    final engine = await open(tester);
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hear Aditi'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(engine.stops, 1);
  });

  testWidgets('a document voice no longer on the phone', (tester) async {
    await tester.runAsync(
      () => folder().writeVoice(
        const SavedVoice(id: 'Priya', locale: 'en-IN', name: 'Priya'),
      ),
    );
    await open(tester);
    expect(
      find.text(
        'Priya is no longer on this phone. Shravya will use Aditi instead.',
      ),
      findsOneWidget,
    );
    expect(find.text('Aditi · English (India) · 1x'), findsOneWidget);
    await tester.tap(find.text('Choose another'));
    await tester.pumpAndSettle();
    expect(find.text('Voice for this document'), findsOneWidget);
    // The saved choice is kept until another is chosen.
    final kept = await tester.runAsync(() => folder().readVoice());
    expect(kept!.name, 'Priya');
  });

  testWidgets('a default voice no longer on the phone', (tester) async {
    await open(
      tester,
      store: MemoryDefaultVoiceStore(
        const SavedVoice(id: 'Sam', locale: 'en-US', name: 'Sam'),
      ),
    );
    expect(
      find.text(
        'Sam is no longer on this phone. Shravya will use Aditi instead.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('no voice for the language: said, with Get a Tamil voice', (
    tester,
  ) async {
    var opened = 0;
    await open(
      tester,
      language: 'ta',
      overrides: [getVoicesProvider.overrideWithValue(() async => opened++)],
    );
    expect(find.text('No Tamil voice on this phone.'), findsOneWidget);
    expect(find.text('Aditi · English (India) · 1x'), findsOneWidget);
    await tester.tap(find.text('Get a Tamil voice'));
    expect(opened, 1);
  });

  group('ST-26: coming back with a new voice', () {
    final tamil = voice('ta-in-x-tag-local', 'ta-IN');

    /// The app goes to the background (the download screen) and back.
    Future<void> comeBack(WidgetTester tester) async {
      for (final st in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(st);
      }
      await files(tester);
    }

    testWidgets('the waiting document picks up the new voice', (tester) async {
      final engine = await open(tester, language: 'ta');
      expect(find.text('No Tamil voice on this phone.'), findsOneWidget);
      expect(find.text('Get a Tamil voice'), findsOneWidget);
      engine.list = [...engine.list, tamil];
      await comeBack(tester);
      expect(find.text('No Tamil voice on this phone.'), findsNothing);
      expect(find.text('Get a Tamil voice'), findsNothing);
      expect(find.text('Tamil (India) voice 1 · 1x'), findsOneWidget);
    });

    testWidgets('nothing downloaded: nothing changes', (tester) async {
      await open(tester, language: 'ta');
      await comeBack(tester);
      expect(find.text('No Tamil voice on this phone.'), findsOneWidget);
      expect(find.text('Aditi · English (India) · 1x'), findsOneWidget);
    });

    testWidgets('a voice chosen for the document is kept', (tester) async {
      await tester.runAsync(
        () => folder().writeVoice(
          const SavedVoice(id: 'Aditi', locale: 'en-IN', name: 'Aditi'),
        ),
      );
      final engine = await open(tester, language: 'ta');
      expect(find.text('Aditi · English (India) · 1x'), findsOneWidget);
      engine.list = [...engine.list, tamil];
      await comeBack(tester);
      expect(find.text('Aditi · English (India) · 1x'), findsOneWidget);
      expect(find.text('Tamil (India) voice 1 · 1x'), findsNothing);
      final kept = await tester.runAsync(() => folder().readVoice());
      expect(kept!.id, 'Aditi');
    });

    testWidgets('the Voices tab shows the new language', (tester) async {
      final engine = await open(tester, language: 'ta');
      engine.list = [...engine.list, tamil];
      await comeBack(tester);
      await tapTab(tester, 'Voices');
      await tester.scrollUntilVisible(
        find.text('Tamil (India) · 1'),
        100,
        scrollable: find
            .ancestor(
              of: find.byType(ChoiceChip).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Tamil (India) · 1'), findsOneWidget);
    });
  });

  testWidgets('no voices at all', (tester) async {
    await open(tester, voices: []);
    expect(find.text('No voices were found on this phone.'), findsOneWidget);
    expect(find.text('Change'), findsNothing);
  });
}
