// Touch targets, labels, contrast and large text on every screen, in both
// themes (tasks G1, G2).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/theme/theme_choice.dart';

import 'helpers.dart';

const _tabs = ['Home', 'Library', 'Voices', 'Settings'];

void main() {
  for (final choice in [ThemeChoice.light, ThemeChoice.dark]) {
    for (final tab in _tabs) {
      testWidgets('G1 guidelines: $tab, ${choice.name}', (tester) async {
        final semantics = tester.ensureSemantics();
        setPhone(tester);
        await pumpApp(tester, store: MemoryThemeChoiceStore(choice));
        await tapTab(tester, tab);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        semantics.dispose();
      });

      testWidgets('G2 text at 200% on 360 x 640: $tab, ${choice.name}', (
        tester,
      ) async {
        setPhone(tester, size: const Size(360, 640), textScale: 2);
        await pumpApp(tester, store: MemoryThemeChoiceStore(choice));
        await tapTab(tester, tab);
        // An overflow is reported as an error and fails the test. Also check
        // that the tab labels are all still there.
        for (final label in _tabs) {
          expect(
            find.descendant(
              of: find.byType(NavigationBar),
              matching: find.text(label),
            ),
            findsOneWidget,
          );
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('G2 Settings scrolls to the version at 200%', (tester) async {
    setPhone(tester, size: const Size(360, 640), textScale: 2);
    await pumpApp(tester);
    await tapTab(tester, 'Settings');
    await tester.scrollUntilVisible(
      find.text('Version 0.1.0 (1)'),
      100,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView).hitTestable(),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Version 0.1.0 (1)').hitTestable(), findsOneWidget);
  });
}
