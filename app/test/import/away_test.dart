// Reading ends while the person is elsewhere (ST-20 spec 4.5, plan 3.5,
// task B3).
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_message.dart';
import 'package:shravya/src/import/import_screen.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya/src/shell/app_shell.dart';
import 'package:shravya_extract/shravya_extract.dart';

import '../helpers.dart';
import 'fakes.dart';

const info = ImportInfo(
  name: 'Annual report.pdf',
  sizeBytes: 2516582,
  type: DocType.pdf,
  id: 'id',
);
const reading = ImportReading(info, page: 12, pageCount: 120);
const ready = ImportReady(info, 120, 8);
final failed = ImportProblem(
  info,
  ImportMessage.error(ExtractionErrors.internal),
);

void main() {
  late FixedController ctrl;

  Future<void> pump(WidgetTester tester, ImportState state) async {
    setPhone(tester);
    ctrl = FixedController(state, []);
    await pumpApp(
      tester,
      overrides: [importControllerProvider.overrideWith(() => ctrl)],
    );
    GoRouterHelper(tester.element(find.byType(NavigationBar)))
        .go('/home/import');
    await settle(tester);
  }

  String path(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(NavigationBar))).state.uri.path;

  test('the import and paste screens count as in view', () {
    expect(onImportScreen('/home/import'), isTrue);
    expect(onImportScreen('/home/paste'), isTrue);
    expect(onImportScreen('/home'), isFalse);
    expect(onImportScreen('/library'), isFalse);
    expect(onImportScreen('/home/preview'), isFalse);
  });

  testWidgets('ready on another tab: a message, no jump; Open', (tester) async {
    await pump(tester, reading);
    await tapTab(tester, 'Voices');
    expect(path(tester), '/voices');
    ctrl.set(ready);
    await settle(tester);
    expect(path(tester), '/voices');
    expect(find.text('Your document is ready.'), findsOneWidget);
    final bar = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(bar.duration, awayMessageTime);
    expect(awayMessageTime, const Duration(seconds: 6));
    await tester.tap(find.text('Open'));
    await settle(tester);
    expect(path(tester), '/home/preview');
  });

  testWidgets('failed on another tab: "Couldn\'t read"; See why', (
    tester,
  ) async {
    await pump(tester, reading);
    await tapTab(tester, 'Settings');
    ctrl.set(failed);
    await settle(tester);
    expect(path(tester), '/settings');
    expect(find.text("Couldn't read Annual report.pdf."), findsOneWidget);
    await tester.tap(find.text('See why'));
    await settle(tester);
    expect(path(tester), '/home/import');
    expect(find.byType(ImportScreen), findsOneWidget);
    expect(find.text('Something went wrong'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('back on Home after being away: Ready with Open', (tester) async {
    await pump(tester, reading);
    await tapTab(tester, 'Voices');
    ctrl.set(ready);
    await settle(tester);
    await tapTab(tester, 'Home');
    expect(path(tester), '/home/import');
    expect(
      find.descendant(
        of: find.byType(ImportScreen),
        matching: find.text('Your document is ready.'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('on the import screen: no message, the preview opens', (
    tester,
  ) async {
    await pump(tester, reading);
    ctrl.set(ready);
    await settle(tester);
    expect(find.byType(SnackBar), findsNothing);
    expect(path(tester), '/home/preview');
  });

  testWidgets('a failure on the import screen: no message', (tester) async {
    await pump(tester, reading);
    ctrl.set(failed);
    await settle(tester);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('only the end of reading gives a message', (tester) async {
    await pump(tester, const ImportChecked(info));
    await tapTab(tester, 'Voices');
    ctrl.set(failed); // Not from Reading.
    await settle(tester);
    expect(find.byType(SnackBar), findsNothing);
  });
}
