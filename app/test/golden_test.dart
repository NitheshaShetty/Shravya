// Screenshots of Home and Settings in Light and Dark (ST-08 task G4, spec
// Q7), of the import screen (ST-09 task G2) and the preview (ST-10 E2).
// Linux only: font drawing differs a little between systems. CI makes and
// checks them; locally they are skipped.
@Tags(['golden'])
library;

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_message.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_screen.dart';
import 'package:shravya/src/preview/start_point.dart';
import 'package:shravya/src/theme/theme_choice.dart';
import 'package:shravya_extract/shravya_extract.dart';

import 'helpers.dart';
import 'import/fakes.dart';
import 'preview/sample.dart';

const _info = ImportInfo(
  name: 'Annual report 2024.pdf',
  sizeBytes: 2516582,
  type: DocType.pdf,
  id: 'id',
);

final _import = <String, ImportState>{
  'checked': const ImportChecked(_info),
  'problem': ImportProblem(
    _info,
    ImportMessage.error(ExtractionErrors.encrypted),
  ),
};

void main() {
  for (final choice in [ThemeChoice.light, ThemeChoice.dark]) {
    for (final tab in ['Home', 'Settings']) {
      testWidgets('${tab.toLowerCase()}_${choice.name}', (tester) async {
        setPhone(tester, size: const Size(390, 844));
        await pumpApp(tester, store: MemoryThemeChoiceStore(choice));
        await tapTab(tester, tab);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/${tab.toLowerCase()}_${choice.name}.png'),
        );
      }, skip: !Platform.isLinux);
    }

    for (final MapEntry(key: name, value: state) in _import.entries) {
      testWidgets('import_${name}_${choice.name}', (tester) async {
        setPhone(tester, size: const Size(390, 844));
        await pumpApp(
          tester,
          store: MemoryThemeChoiceStore(choice),
          overrides: [
            importControllerProvider.overrideWith(
              () => FixedController(state, []),
            ),
          ],
        );
        GoRouterHelper(tester.element(find.byType(NavigationBar)))
            .go('/home/import');
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/import_${name}_${choice.name}.png'),
        );
      }, skip: !Platform.isLinux);
    }

    // ST-10 task E2: the top of a PDF with a start point and skipped text,
    // then the sheet.
    testWidgets('preview_${choice.name}', (tester) async {
      setPhone(tester, size: const Size(390, 844));
      final doc = sampleDoc();
      await pumpApp(
        tester,
        store: MemoryThemeChoiceStore(choice),
        overrides: [
          importControllerProvider.overrideWith(
            () => FixedController(sampleReady(), []),
          ),
          previewDocumentProvider.overrideWith((ref) => doc),
        ],
      );
      GoRouterHelper(tester.element(find.byType(NavigationBar)))
          .go('/home/preview');
      await tester.pumpAndSettle();
      ProviderScope.containerOf(tester.element(find.byType(PreviewScreen)))
          .read(previewControllerProvider.notifier)
          .state = PreviewSettings(
        scope: scopeAt(block(1, 3, 'x')),
        resolved: resolvedAt(
          doc.map,
          block(1, 3, 'x'),
          now: DateTime.utc(2026),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/preview_${choice.name}.png'),
      );
      await tester.tap(find.text('Overview'));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/preview_sheet_${choice.name}.png'),
      );
    }, skip: !Platform.isLinux);
  }
}
