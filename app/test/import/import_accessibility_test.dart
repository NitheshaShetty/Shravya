// Touch targets, labels, contrast and large text on the import screens, in
// both themes (task G1, as ST-08 G1-G2).
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_message.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya/src/theme/theme_choice.dart';
import 'package:shravya_extract/shravya_extract.dart';

import '../helpers.dart';
import 'fakes.dart';

const _info = ImportInfo(
  name: 'A rather long document name for a phone screen.pdf',
  sizeBytes: 2516582,
  type: DocType.pdf,
  id: 'id',
);

final _screens = <String, (String, ImportState)>{
  'checked': ('/home/import', const ImportChecked(_info)),
  'refused': (
    '/home/import',
    const ImportChecked(
      ImportInfo(name: 'Old.doc', sizeBytes: 30000),
      ImportMessages.oldOrLockedWord,
    ),
  ),
  'reading': ('/home/import', const ImportReading(_info)),
  'ready': (
    '/home/import',
    ImportReady(
      _info,
      120,
      8,
      ImportMessage.verdict(
        const ExtractionVerdict(
          VerdictKind.readable,
          pictureOnlyPages: [4, 9, 12, 20],
        ),
      ),
    ),
  ),
  'scanned': (
    '/home/import',
    ImportProblem(
      _info,
      ImportMessage.verdict(
        const ExtractionVerdict(VerdictKind.scanned, textPages: 3),
      )!,
      textPages: 3,
    ),
  ),
  'paste': ('/home/paste', const ImportIdle()),
};

void main() {
  Future<void> open(
    WidgetTester tester,
    ThemeChoice choice,
    String at,
    ImportState state,
  ) async {
    await pumpApp(
      tester,
      store: MemoryThemeChoiceStore(choice),
      overrides: [
        importControllerProvider.overrideWith(() => FixedController(state, [])),
      ],
    );
    GoRouterHelper(tester.element(find.byType(NavigationBar))).go(at);
    await settle(tester);
  }

  for (final choice in [ThemeChoice.light, ThemeChoice.dark]) {
    for (final MapEntry(key: name, value: (at, state)) in _screens.entries) {
      testWidgets('G1 guidelines: $name, ${choice.name}', (tester) async {
        final semantics = tester.ensureSemantics();
        setPhone(tester);
        await open(tester, choice, at, state);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        semantics.dispose();
      });

      testWidgets('G1 text at 200% on 360 x 640: $name, ${choice.name}', (
        tester,
      ) async {
        setPhone(tester, size: const Size(360, 640), textScale: 2);
        await open(tester, choice, at, state);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('G1 Home card at 200%: ${choice.name}', (tester) async {
      setPhone(tester, size: const Size(360, 640), textScale: 2);
      await pumpApp(tester, store: MemoryThemeChoiceStore(choice));
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('Paste text'),
        100,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView).hitTestable(),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Paste text').hitTestable(), findsOneWidget);
    });
  }
}
