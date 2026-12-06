// ST-17 D2: the ST-08 checks on Home with the "Continue listening" card,
// both app themes and 200% text on 360 x 640, and the card's colour pairs.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/home/continue_card.dart';
import 'package:shravya/src/theme/theme_choice.dart';
import 'package:shravya/src/theme/tokens.dart';

import '../helpers.dart';
import 'continue_card_test.dart' show aditi, keptSample, placeOn;
import '../voices/fake_engine.dart';

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('continue_a11y_');
    await Directory('${tmp.path}/sample').create();
  });
  tearDown(() async {
    try {
      await tmp.delete(recursive: true);
    } on FileSystemException {
      // Windows: a write started in fake time may still hold a file.
    }
  });

  Future<void> home(WidgetTester tester, ThemeChoice choice) async {
    await pumpApp(
      tester,
      store: MemoryThemeChoiceStore(choice),
      engine: FakeEngine([aditi]),
      overrides: keptSample(tmp, place: placeOn(9)),
    );
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.byType(ContinueCard), findsOneWidget);
  }

  for (final choice in [ThemeChoice.light, ThemeChoice.dark]) {
    testWidgets('guidelines with the card, ${choice.name}', (tester) async {
      final semantics = tester.ensureSemantics();
      setPhone(tester);
      await home(tester, choice);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantics.dispose();
    });

    testWidgets('200% on 360 x 640 with the card, ${choice.name}', (
      tester,
    ) async {
      setPhone(tester, size: const Size(360, 640), textScale: 2);
      await home(tester, choice);
      // An overflow is reported as an error and fails the test.
      expect(tester.takeException(), isNull);
      // Every line of the card is there, and the import card below it.
      for (final text in [
        'Q3 Product Spec',
        '4. Roadmap · Page 9 of 12',
        'Voice: Aditi · English (India) · 1x',
      ]) {
        expect(find.text(text), findsOneWidget);
      }
      // The Play button stays round and its full size.
      final play = tester.getSize(
        find.bySemanticsLabel('Resume playback').first,
      );
      expect(play.width, greaterThanOrEqualTo(ContinueSize.play));
      await tester.scrollUntilVisible(
        find.text('Turn a document into audio'),
        100,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView).hitTestable(),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(tester.takeException(), isNull);
    });
  }

  test("the card's colours", () {
    double ratio(Color a, Color b) {
      final la = a.computeLuminance(), lb = b.computeLuminance();
      final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
      return (hi + 0.05) / (lo + 0.05);
    }

    for (final (text, background, what) in [
      (PlayerColors.text, PlayerColors.background, 'the title'),
      (PlayerColors.textSoft, PlayerColors.background, 'the place, the voice'),
      (PlayerColors.background, PlayerColors.text, 'the Play icon'),
    ]) {
      expect(ratio(text, background), greaterThanOrEqualTo(4.5), reason: what);
    }
    // Shapes that carry meaning: 3:1 (WCAG 1.4.11).
    for (final (a, b, what) in [
      (PlayerColors.amber, PlayerColors.background, 'the progress'),
      (PlayerColors.text, PlayerColors.background, 'the Play button'),
      (PlayerColors.link, PlayerColors.raised, 'the file icon'),
    ]) {
      expect(ratio(a, b), greaterThanOrEqualTo(3), reason: what);
    }
  });
}
