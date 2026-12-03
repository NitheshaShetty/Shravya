// Screenshots of Home and Settings in Light and Dark (ST-08 task G4, spec
// Q7), and of the import screen (ST-09 task G2).
// Linux only: font drawing differs a little between systems. CI makes and
// checks them; locally they are skipped.
@Tags(['golden'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_message.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya/src/theme/theme_choice.dart';
import 'package:shravya_extract/shravya_extract.dart';

import 'helpers.dart';
import 'import/fakes.dart';

const _info = ImportInfo(
  name: 'Annual report 2024.pdf',
  sizeBytes: 2516582,
  type: DocType.pdf,
  id: 'id',
);

final _import = <String, ImportState>{
  'checked': const ImportChecked(_info),
  'ready': ImportReady(
    _info,
    120,
    8,
    ImportMessage.verdict(
      const ExtractionVerdict(VerdictKind.readable, pictureOnlyPages: [4, 9]),
    ),
  ),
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
  }
}
