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

/// Runs [check] with the preview's text scrolled so no line is cut by the
/// bottom of the list, then scrolls back. The contrast check reads a cut
/// line's few visible pixels as unreadable text; on a phone the next scroll
/// shows it whole (ST-13 D1).
Future<void> withUncutPreviewText(
  WidgetTester tester,
  Future<void> Function() check,
) async {
  final list = find.byType(Scrollable).first;
  final pos = tester.state<ScrollableState>(list).position;
  final was = pos.pixels;
  for (var i = 0; i < 8; i++) {
    final bottom = tester.getRect(list).bottom;
    double? cut;
    // Lines, and the tappable blocks around them.
    for (final e
        in find
            .descendant(
              of: list,
              matching: find.byWidgetPredicate(
                (w) => w is RichText || w is InkWell,
              ),
            )
            .evaluate()) {
      final box = e.renderObject;
      if (box is! RenderBox || !box.hasSize) continue;
      final r = box.localToGlobal(Offset.zero) & box.size;
      // A line close to the edge counts as cut too: its semantics box is a
      // little taller than the text, and the check would read the bar's
      // border as the text colour.
      if (r.top < bottom && r.bottom > bottom - 12) {
        cut = r.bottom - bottom + 13;
      }
    }
    if (cut == null) break;
    pos.jumpTo((pos.pixels + cut).clamp(0, pos.maxScrollExtent));
    await tester.pump();
  }
  await check();
  pos.jumpTo(was);
  await tester.pump();
}

/// Taps a Play button in the listening bar, which opens the player
/// (ST-14), and closes the player again to get back to the bar.
Future<void> playFromBar(WidgetTester tester, Finder play) async {
  await tester.tap(play);
  await tester.pumpAndSettle();
  final minimise = find.byTooltip('Minimise player');
  if (minimise.evaluate().isNotEmpty) {
    await tester.tap(minimise);
    await tester.pumpAndSettle();
  }
}
