import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/app.dart';
import 'package:shravya/src/theme/theme_choice.dart';
import 'package:shravya/src/voices/saved_voice.dart';
import 'package:shravya/src/voices/voice_engine.dart';
import 'package:shravya/src/voices/voice_state.dart';

import 'voices/fake_engine.dart';

/// The voices of the fake engine pumpApp uses unless told otherwise.
final testVoices = [
  voice('en-in-x-ena-local', 'en-IN', quality: 'very high'),
  voice('Lekha', 'hi-IN', name: 'Lekha', quality: 'enhanced'),
];

/// Sets the test phone's size (logical pixels), light or dark setting and
/// text size. Everything is reset when the test ends.
void setPhone(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  Brightness brightness = Brightness.light,
  double textScale = 1,
}) {
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = size * 3;
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
}

/// Starts the whole app with [store] holding the theme choice, and any
/// other [overrides].
Future<void> pumpApp(
  WidgetTester tester, {
  ThemeChoiceStore? store,
  List<Override> overrides = const [],
  VoiceEngine? engine,
  DefaultVoiceStore? voiceStore,
  String phoneLocale = 'en-IN',
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        themeChoiceStoreProvider.overrideWithValue(
          store ?? MemoryThemeChoiceStore(),
        ),
        // The phone's speech engine: a fake with two voices (ST-12).
        voiceEngineProvider.overrideWithValue(engine ?? FakeEngine(testVoices)),
        defaultVoiceStoreProvider.overrideWithValue(
          voiceStore ?? MemoryDefaultVoiceStore(),
        ),
        phoneLocaleProvider.overrideWithValue(phoneLocale),
        ...overrides,
      ],
      child: const ShravyaApp(),
    ),
  );
  await tester.pumpAndSettle();
}

/// The brightness of the theme the screens are using now.
Brightness appBrightness(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(NavigationBar))).brightness;

/// Taps a tab in the bottom bar by its label.
Future<void> tapTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}
