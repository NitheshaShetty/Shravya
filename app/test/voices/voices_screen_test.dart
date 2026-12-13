// The Voices tab (ST-12 task D1).
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/voices/get_voices.dart';
import 'package:shravya/src/voices/saved_voice.dart';
import 'package:shravya/src/voices/voice_engine.dart';
import 'package:shravya/src/voices/voice_list.dart';

import '../helpers.dart';
import 'fake_engine.dart';

final enCode = voice('en-in-x-ena-local', 'en-IN', quality: 'very high');
final aditi = voice('Aditi', 'en-IN', name: 'Aditi', quality: 'normal');
final sam = voice('en-us-x-sfg-network', 'en-US', needsInternet: true);
final lekha = voice('Lekha', 'hi-IN', name: 'Lekha', quality: 'enhanced');
final four = [enCode, aditi, sam, lekha];

/// A list that never finishes loading.
class _SlowEngine extends FakeEngine {
  _SlowEngine() : super([]);
  final never = Completer<List<RawVoice>>();
  @override
  Future<List<RawVoice>> voices() => never.future;
}

Finder filter() => find
    .ancestor(
      of: find.byType(ChoiceChip).first,
      matching: find.byType(Scrollable),
    )
    .first;

void main() {
  Future<void> open(
    WidgetTester tester, {
    FakeEngine? engine,
    DefaultVoiceStore? store,
    String phone = 'en-IN',
    Size size = const Size(390, 844),
    List<Object> overrides = const [],
  }) async {
    setPhone(tester, size: size);
    await pumpApp(
      tester,
      engine: engine ?? FakeEngine(four),
      voiceStore: store,
      phoneLocale: phone,
      overrides: overrides.cast(),
    );
    await tapTab(tester, 'Voices');
  }

  testWidgets('the filter starts on the phone language, with counts', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('English (India) · 2'), findsOneWidget);
    // The filter scrolls sideways.
    await tester.scrollUntilVisible(
      find.text('Hindi (India) · 1'),
      100,
      scrollable: filter(),
    );
    expect(find.text('English (United States) · 1'), findsOneWidget);
    final chip = tester.widget<ChoiceChip>(
      find.ancestor(
        of: find.text('English (India) · 2'),
        matching: find.byType(ChoiceChip),
      ),
    );
    expect(chip.selected, isTrue);
    expect(find.byType(VoiceRow), findsNWidgets(2));
    // Readable names first, then numbered codes.
    expect(find.text('Aditi'), findsOneWidget);
    expect(find.text('English (India) voice 1'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Aditi')).dy,
      lessThan(tester.getTopLeft(find.text('English (India) voice 1')).dy),
    );
    await tester.tap(find.text('Hindi (India) · 1'));
    await tester.pumpAndSettle();
    expect(find.text('Lekha'), findsOneWidget);
    expect(find.byType(VoiceRow), findsOneWidget);
    await tester.drag(filter(), const Offset(1000, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All languages'));
    await tester.pumpAndSettle();
    expect(find.byType(VoiceRow), findsNWidgets(4));
  });

  testWidgets('a phone language without voices starts on all languages', (
    tester,
  ) async {
    await open(tester, phone: 'ta-IN');
    expect(find.byType(VoiceRow), findsNWidgets(4));
  });

  testWidgets('tags: quality and needs internet', (tester) async {
    await open(tester, phone: 'en-US');
    expect(
      find.text('English (United States) · Needs internet'),
      findsOneWidget,
    );
    await tester.tap(find.text('All languages'));
    await tester.pumpAndSettle();
    expect(find.text('English (India) · High quality'), findsOneWidget);
    expect(find.text('English (India) · Standard'), findsOneWidget);
  });

  testWidgets('400 voices are built lazily', (tester) async {
    final many = [
      for (var i = 0; i < 400; i++)
        voice('en-in-x-e${i.toString().padLeft(3, '0')}-local', 'en-IN'),
    ];
    await open(tester, engine: FakeEngine(many));
    expect(find.text('English (India) · 400'), findsOneWidget);
    expect(
      find.byType(VoiceRow, skipOffstage: false).evaluate().length,
      lessThan(30),
    );
    expect(find.text('English (India) voice 1'), findsOneWidget);
  });

  testWidgets('play, stop, and another voice', (tester) async {
    final engine = FakeEngine(four);
    await open(tester, engine: engine);
    await tester.tap(find.byTooltip('Hear Aditi'));
    await tester.pumpAndSettle();
    expect(engine.spoken.single.$1.id, 'Aditi');
    expect(
      engine.spoken.single.$2,
      'Hello. This is how your documents will sound.',
    );
    expect(find.byTooltip('Stop Aditi'), findsOneWidget);
    await tester.tap(find.byTooltip('Hear English (India) voice 1'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Hear Aditi'), findsOneWidget);
    expect(find.byTooltip('Stop English (India) voice 1'), findsOneWidget);
    await tester.tap(find.byTooltip('Stop English (India) voice 1'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Hear English (India) voice 1'), findsOneWidget);
    expect(engine.stops, 1);
  });

  testWidgets('a failed sample says so', (tester) async {
    final engine = FakeEngine(four, autoStart: false);
    await open(tester, engine: engine);
    await tester.tap(find.byTooltip('Hear Aditi'));
    await tester.pump();
    engine.emit(const SampleFailed());
    await tester.pumpAndSettle();
    expect(find.text("Couldn't play the sample."), findsOneWidget);
    await tester.tap(find.text('All languages'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hear English (United States) voice 1'));
    await tester.pump();
    engine.emit(const SampleFailed(network: true));
    await tester.pumpAndSettle();
    expect(
      find.text("Needs internet. Try again when you're online."),
      findsOneWidget,
    );
  });

  testWidgets('leaving the tab stops the sample', (tester) async {
    final engine = FakeEngine(four);
    await open(tester, engine: engine);
    await tester.tap(find.byTooltip('Hear Aditi'));
    await tester.pumpAndSettle();
    await tapTab(tester, 'Home');
    expect(engine.stops, 1);
    await tapTab(tester, 'Voices');
    expect(find.byTooltip('Hear Aditi'), findsOneWidget);
  });

  testWidgets('choosing the default voice', (tester) async {
    final store = MemoryDefaultVoiceStore();
    await open(tester, store: store);
    await tester.tap(find.text('Aditi'));
    await tester.pumpAndSettle();
    expect(find.text('Aditi is now your default voice'), findsOneWidget);
    expect(
      store.saved,
      const SavedVoice(id: 'Aditi', locale: 'en-IN', name: 'Aditi'),
    );
    expect(find.text('English (India) · Default · Standard'), findsOneWidget);
  });

  testWidgets('a default voice no longer on the phone', (tester) async {
    final store = MemoryDefaultVoiceStore(
      const SavedVoice(id: 'Priya', locale: 'hi-IN', name: 'Priya'),
    );
    await open(tester, store: store);
    expect(
      find.text(
        'Priya is no longer on this phone. '
        'Shravya will use English (India) voice 1 instead.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('no voices: the message and the speech settings', (tester) async {
    var opened = 0;
    await open(
      tester,
      engine: FakeEngine([]),
      overrides: [
        openSpeechSettingsProvider.overrideWithValue(() async => opened++),
      ],
    );
    expect(find.text('No voices were found on this phone.'), findsOneWidget);
    await tester.tap(find.text('Open speech settings'));
    expect(opened, 1);
  });

  testWidgets('an engine error reads as no voices', (tester) async {
    await open(tester, engine: FakeEngine([])..listError = Exception('x'));
    expect(find.text('No voices were found on this phone.'), findsOneWidget);
  });

  testWidgets('loading', (tester) async {
    setPhone(tester);
    await pumpApp(tester, engine: _SlowEngine());
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Voices'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Loading voices…'), findsOneWidget);
  });

  group('ST-26: Get more voices', () {
    Future<void> toEnd(WidgetTester tester) => tester.scrollUntilVisible(
      find.byType(MoreVoices),
      300,
      scrollable: find.byType(Scrollable).last,
    );

    testWidgets('the line ends the list, and the button opens the screen', (
      tester,
    ) async {
      var opened = 0;
      await open(
        tester,
        overrides: [getVoicesProvider.overrideWithValue(() async => opened++)],
      );
      await toEnd(tester);
      expect(find.text("Don't see your language?"), findsOneWidget);
      // Below the last voice row.
      expect(
        tester.getTopLeft(find.byType(MoreVoices)).dy,
        greaterThan(tester.getBottomLeft(find.byType(VoiceRow).last).dy),
      );
      await tester.tap(find.text('Get more voices'));
      expect(opened, 1);
    });

    testWidgets('it shows with "All languages" and with another filter', (
      tester,
    ) async {
      await open(tester);
      for (final chip in ['All languages', 'Hindi (India) · 1']) {
        await tester.scrollUntilVisible(
          find.text(chip),
          100,
          scrollable: filter(),
        );
        await tester.tap(find.text(chip));
        await tester.pumpAndSettle();
        await toEnd(tester);
        expect(find.text('Get more voices'), findsOneWidget, reason: chip);
        await tester.scrollUntilVisible(
          find.byType(ChoiceChip).first,
          -300,
          scrollable: find.byType(Scrollable).last,
        );
      }
    });

    testWidgets('the screen reader hears where it goes', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester);
      await toEnd(tester);
      expect(
        find.bySemanticsLabel(
          "Get more voices, opens your phone's speech settings",
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('iPhone: directions, no button', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        await open(tester);
        await toEnd(tester);
        expect(
          find.text(
            "Don't see your language? Add voices in Settings, "
            'Accessibility, Spoken Content, Voices.',
          ),
          findsOneWidget,
        );
        expect(find.text('Get more voices'), findsNothing);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('not while loading, and not with no voices', (tester) async {
      setPhone(tester);
      await pumpApp(tester, engine: _SlowEngine());
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Voices'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(MoreVoices), findsNothing);
    });

    testWidgets('no voices: no extra line', (tester) async {
      await open(tester, engine: FakeEngine([]));
      expect(find.byType(MoreVoices), findsNothing);
    });
  });
}
