// The Home card, the import screen and the paste screen (tasks F1-F3).
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_message.dart';
import 'package:shravya/src/import/import_screen.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/paste_screen.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya_extract/shravya_extract.dart';

import '../helpers.dart';
import 'fakes.dart';

/// A controller with a set state that records what was asked of it.
class FixedController extends ImportController {
  FixedController(this.start, this.calls);

  final ImportState start;
  final List<String> calls;

  @override
  ImportState build() => start;

  void set(ImportState s) => state = s;

  @override
  Future<void> pickFile() async => calls.add('pickFile');
  @override
  Future<void> pasteText(String text, {required String fallbackTitle}) async {
    calls.add('paste:$text|$fallbackTitle');
    state = ImportReading(
      ImportInfo(name: 'x', sizeBytes: text.length, type: DocType.txt),
    );
  }

  @override
  Future<void> read() async => calls.add('read');
  @override
  Future<void> cancel() async => calls.add('cancel');
  @override
  void listenToTextPages() => calls.add('listen');
  @override
  Future<void> remove() async {
    calls.add('remove');
    state = const ImportIdle();
  }
}

const info = ImportInfo(
  name: 'Annual report.pdf',
  sizeBytes: 2516582,
  type: DocType.pdf,
  id: 'id',
);

/// Lets page moves finish. Not pumpAndSettle: the busy spinner never stops.
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  late List<String> calls;
  late FixedController ctrl;

  setUp(() => calls = []);

  Future<void> pump(
    WidgetTester tester,
    ImportState state, {
    String at = '/home',
    FakePicker? picker,
    Size size = const Size(390, 844),
  }) async {
    setPhone(tester, size: size);
    ctrl = FixedController(state, calls);
    await pumpApp(
      tester,
      overrides: [
        importControllerProvider.overrideWith(() => ctrl),
        documentPickerProvider.overrideWithValue(picker ?? FakePicker()),
      ],
    );
    if (at != '/home') {
      GoRouterHelper(tester.element(find.byType(NavigationBar))).go(at);
      await settle(tester);
    }
  }

  group('Home card (F1)', () {
    testWidgets('both buttons are labelled and at least 48 x 48', (
      tester,
    ) async {
      await pump(tester, const ImportIdle());
      final semantics = tester.ensureSemantics();
      for (final label in [
        'Choose a PDF, Word or text file',
        'Paste text to listen to',
      ]) {
        final f = find.bySemanticsLabel(label);
        expect(f, findsOneWidget, reason: label);
        final size = tester.getSize(
          find.ancestor(of: f, matching: find.bySubtype<ButtonStyleButton>()),
        );
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }
      expect(find.bySemanticsLabel('PDF, DOCX or TXT, up to 50 MB'), findsOne);
      expect(find.text('up to 50 MB'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('Choose a file asks the controller to pick', (tester) async {
      await pump(tester, const ImportIdle());
      await tester.tap(find.text('Choose a file'));
      await tester.pumpAndSettle();
      expect(calls, ['pickFile']);
    });

    testWidgets('a picked file opens the import screen', (tester) async {
      await pump(tester, const ImportIdle());
      ctrl.set(const ImportCopying('Annual report.pdf'));
      await settle(tester);
      expect(find.byType(ImportScreen), findsOneWidget);
      expect(find.text('Opening file...'), findsOneWidget);
      // The bottom bar stays.
      expect(find.byType(NavigationBar), findsOneWidget);
    });

    testWidgets('Paste text opens the paste screen', (tester) async {
      await pump(tester, const ImportIdle());
      await tester.tap(find.text('Paste text'));
      await tester.pumpAndSettle();
      expect(find.byType(PasteScreen), findsOneWidget);
    });
  });

  group('import screen (F2)', () {
    testWidgets('checked: name, size, type, Continue and Remove', (
      tester,
    ) async {
      await pump(tester, const ImportChecked(info), at: '/home/import');
      expect(find.text('Annual report.pdf'), findsOneWidget);
      expect(find.text('2.4 MB · PDF'), findsOneWidget);
      expect(
        find.text('The file looks fine. Tap Continue to read it.'),
        findsOne,
      );
      await tester.tap(find.text('Continue'));
      expect(calls, ['read']);
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(calls, ['read', 'remove']);
      expect(find.byType(ImportScreen), findsNothing);
    });

    testWidgets('checked with a problem: the message, no Continue', (
      tester,
    ) async {
      await pump(
        tester,
        const ImportChecked(
          ImportInfo(name: 'Old.doc', sizeBytes: 30000),
          ImportMessages.oldOrLockedWord,
        ),
        at: '/home/import',
      );
      expect(find.text('Old or protected Word file'), findsOneWidget);
      expect(find.text('29 KB'), findsOneWidget);
      expect(find.text('Continue'), findsNothing);
      await tester.tap(find.text('Choose another file'));
      expect(calls, ['pickFile']);
    });

    testWidgets('reading: the line and Cancel; Back cancels', (tester) async {
      await pump(tester, const ImportReading(info), at: '/home/import');
      expect(find.text('Reading your document...'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      expect(calls, ['cancel']);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(calls, ['cancel', 'cancel']);
      expect(find.byType(ImportScreen), findsOneWidget);
    });

    testWidgets('checked: Back removes and goes Home', (tester) async {
      await pump(tester, const ImportChecked(info), at: '/home/import');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(calls, ['remove']);
      expect(find.byType(ImportScreen), findsNothing);
    });

    testWidgets('ready: pages, sections, the skipped pages, Done', (
      tester,
    ) async {
      await pump(
        tester,
        ImportReady(
          info,
          120,
          8,
          ImportMessage.verdict(
            const ExtractionVerdict(
              VerdictKind.readable,
              pictureOnlyPages: [4, 9],
            ),
          ),
        ),
        at: '/home/import',
      );
      expect(find.text('Ready: 120 pages, 8 sections.'), findsOneWidget);
      expect(
        find.text('Pages 4 and 9 have no text to read. They will be skipped.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(calls, ['remove']);
    });

    testWidgets('problem: the ST-07 message and Choose another file', (
      tester,
    ) async {
      await pump(
        tester,
        ImportProblem(info, ImportMessage.error(ExtractionErrors.encrypted)),
        at: '/home/import',
      );
      expect(find.text('Protected file'), findsOneWidget);
      expect(
        find.text(
          'This file is locked with a password. Open it in another app, '
          'remove the password, and try again.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Listen to'), findsNothing);
      await tester.tap(find.text('Choose another file'));
      expect(calls, ['pickFile']);
    });

    testWidgets('scanned with text pages: listen to them', (tester) async {
      await pump(
        tester,
        ImportProblem(
          info,
          ImportMessage.verdict(
            const ExtractionVerdict(VerdictKind.scanned, textPages: 3),
          )!,
          textPages: 3,
        ),
        at: '/home/import',
      );
      expect(find.text('Scanned document'), findsOneWidget);
      await tester.tap(find.text('Listen to the 3 pages with text'));
      expect(calls, ['listen']);
    });

    testWidgets('a long name keeps its extension', (tester) async {
      await pump(
        tester,
        const ImportChecked(
          ImportInfo(
            name:
                'A very long document name that will never fit on one line '
                'of a phone screen 2024.pdf',
            sizeBytes: 512 * 1024,
            type: DocType.pdf,
            id: 'id',
          ),
        ),
        at: '/home/import',
        size: const Size(360, 740),
      );
      final shown = tester
          .widgetList<Text>(find.textContaining('…'))
          .single
          .data!;
      expect(shown, startsWith('A very long'));
      expect(shown, endsWith('024.pdf'));
      expect(find.text('512 KB · PDF'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('paste screen (F3)', () {
    void clipboard(WidgetTester tester, String? text) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => call.method == 'Clipboard.getData'
            ? (text == null ? null : {'text': text})
            : null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
    }

    testWidgets('Continue only when there is text', (tester) async {
      await pump(tester, const ImportIdle(), at: '/home/paste');
      expect(find.text('Continue'), findsNothing);
      await tester.enterText(find.byType(TextField), '   \n ');
      await tester.pump();
      expect(find.text('Continue'), findsNothing);
      await tester.enterText(find.byType(TextField), 'Hello');
      await tester.pump();
      expect(find.text('Continue'), findsOneWidget);
    });

    testWidgets('Paste fills from the clipboard', (tester) async {
      clipboard(tester, 'From the clipboard');
      await pump(tester, const ImportIdle(), at: '/home/paste');
      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();
      expect(find.text('From the clipboard'), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);
    });

    testWidgets('an empty clipboard says so', (tester) async {
      clipboard(tester, null);
      await pump(tester, const ImportIdle(), at: '/home/paste');
      await tester.tap(find.text('Paste'));
      await tester.pump();
      expect(find.text('There is no text to paste.'), findsOneWidget);
    });

    testWidgets('Continue reads the text on the import screen', (tester) async {
      await pump(tester, const ImportIdle(), at: '/home/paste');
      await tester.enterText(find.byType(TextField), 'My notes\nMore');
      await tester.pump();
      await tester.tap(find.text('Continue'));
      await settle(tester);
      expect(calls, ['paste:My notes\nMore|Pasted text']);
      expect(find.byType(ImportScreen), findsOneWidget);
      expect(find.text('Reading your document...'), findsOneWidget);
    });
  });
}
