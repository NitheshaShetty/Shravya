// Screenshots of Home and Settings in Light and Dark (task G4, spec Q7).
// Linux only: font drawing differs a little between systems. CI makes and
// checks them; locally they are skipped.
@Tags(['golden'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/theme/theme_choice.dart';

import 'helpers.dart';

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
  }
}
