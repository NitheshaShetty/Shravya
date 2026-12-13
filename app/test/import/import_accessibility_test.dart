// Touch targets, labels, contrast and large text on the import screens, in
// both themes (task G1, as ST-08 G1-G2).
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_message.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya/src/theme/app_theme.dart';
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
  // ST-20 B4.
  'reading pages': (
    '/home/import',
    const ImportReading(_info, page: 12, pageCount: 120),
  ),
  'cancelled': ('/home/import', const ImportCancelled(_info)),
  'try again': (
    '/home/import',
    ImportProblem(_info, ImportMessage.error(ExtractionErrors.internal)),
  ),
  'ready after away': ('/home/import', const ImportReady(_info, 120, 8)),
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
      overrides: [...fixedImport(state, [])],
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

    // ST-20 B4: the message when reading ends on another tab.
    Future<void> away(WidgetTester tester, ImportState end) async {
      final ctrl = FixedController(
        const ImportReading(_info, page: 12, pageCount: 120),
        [],
      );
      await pumpApp(
        tester,
        store: MemoryThemeChoiceStore(choice),
        overrides: [importControllerProvider.overrideWith(() => ctrl)],
      );
      GoRouterHelper(tester.element(find.byType(NavigationBar)))
          .go('/home/import');
      await settle(tester);
      await tapTab(tester, 'Voices');
      ctrl.set(end);
      await settle(tester);
      expect(find.byType(SnackBar), findsOneWidget);
    }

    for (final (name, end) in [
      ('ready', const ImportReady(_info, 120, 8) as ImportState),
      (
        'failed',
        ImportProblem(_info, ImportMessage.error(ExtractionErrors.internal)),
      ),
    ]) {
      testWidgets('ST-20 B4 away message: $name, ${choice.name}', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        setPhone(tester);
        await away(tester, end);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        // No screen contrast check here: on a wrapped line Flutter's check
        // reads the letters' soft edges as the text colour (3.84 for real
        // colours of 14.6:1). The colours are checked one by one below, as
        // ST-14 does for the player.
        semantics.dispose();
      });

      testWidgets('ST-20 B4 away message at 200%: $name, ${choice.name}', (
        tester,
      ) async {
        setPhone(tester, size: const Size(360, 640), textScale: 2);
        await away(tester, end);
        expect(tester.takeException(), isNull);
        expect(
          find.text(name == 'ready' ? 'Open' : 'See why').hitTestable(),
          findsOneWidget,
        );
      });
    }

    test('ST-20 B4 away message colours: ${choice.name}', () {
      final scheme = buildTheme(
        choice == ThemeChoice.dark ? Brightness.dark : Brightness.light,
      ).colorScheme;
      double ratio(Color a, Color b) {
        final x = a.computeLuminance(), y = b.computeLuminance();
        return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
      }

      // SnackBar defaults: the text, and the action, on inverseSurface.
      expect(
        ratio(scheme.inverseSurface, scheme.onInverseSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        ratio(scheme.inverseSurface, scheme.inversePrimary),
        greaterThanOrEqualTo(4.5),
      );
    });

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
