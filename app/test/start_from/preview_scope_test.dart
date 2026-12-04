// The preview keeps a scope (ST-11 task B1).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/start_from/scope_file.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../import/fakes.dart';
import '../preview/sample.dart';

void main() {
  late Directory tmp;
  late ProviderContainer c;
  late ImportFolder folder;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('preview_scope_');
    folder = ImportStore(tmp).folder('sample');
    await folder.dir.create();
    c = ProviderContainer(
      overrides: [
        importControllerProvider.overrideWith(
          () => FixedController(sampleReady(), []),
        ),
        importStoreProvider.overrideWithValue(ImportStore(tmp)),
      ],
    );
  });
  tearDown(() async {
    c.dispose();
    await tmp.delete(recursive: true);
  });

  PreviewController ctrl() => c.read(previewControllerProvider.notifier);
  PreviewSettings state() => c.read(previewControllerProvider);
  ResolvedScope resolved(String block, int page, {String? end}) =>
      ResolvedScope(
        start: Position(
          documentId: 'd',
          fingerprint: 'f',
          block: block,
          offset: 0,
          page: page,
          section: 's1',
          updatedAt: '2026-12-04T00:00:00Z',
        ),
        endBlock: end,
        skippedPages: const [],
        containingSection: 's1',
      );

  test('the whole document by default; no file', () {
    expect(state().scope, isA<WholeScope>());
    expect(state().start, isNull);
    expect(folder.scopeFile.existsSync(), isFalse);
  });

  const kinds = <Scope>[
    StartFromScope(PageTarget(5)),
    StartFromScope(SectionTarget('s3')),
    SectionOnlyScope('s3'),
    PageRangeScope(2, 7),
  ];
  for (final scope in kinds) {
    test(
      'choose ${scope.toJson()['kind']}: on screen and in the file',
      () async {
        await ctrl().choose(scope, resolved('p5-b1', 5, end: 'p7-b2'));
        expect(state().scope.toJson(), scope.toJson());
        expect(state().start!.block, 'p5-b1');
        expect(state().resolved!.endBlock, 'p7-b2');
        expect(jsonDecode(folder.scopeFile.readAsStringSync()), scope.toJson());
      },
    );
  }

  test('a tapped paragraph is a block scope; excluded text is not', () async {
    final doc = sampleDoc();
    await ctrl().chooseStart(doc.map, block(1, 3, 'x'));
    expect(jsonDecode(folder.scopeFile.readAsStringSync())['target'], {
      'type': 'block',
      'block': 'p1-b3',
    });
    await ctrl().chooseStart(
      doc.map,
      block(2, 1, 'Header', role: BlockRole.header),
    );
    expect(state().start!.block, 'p1-b3'); // Unchanged.
  });

  test('a new choice replaces the old; reset goes back to the start', () async {
    await ctrl().choose(const PageRangeScope(2, 7), resolved('p2-b1', 2));
    await ctrl().choose(const SectionOnlyScope('s3'), resolved('p9-b1', 9));
    expect(
      jsonDecode(folder.scopeFile.readAsStringSync())['kind'],
      'sectionOnly',
    );
    ctrl().showSkipped(false);
    await ctrl().reset();
    expect(state().scope, isA<WholeScope>());
    expect(state().start, isNull);
    expect(state().showSkipped, isFalse); // Kept.
    expect(folder.scopeFile.existsSync(), isFalse);
  });

  test('a failed write keeps the choice for the session', () async {
    await folder.dir.delete(recursive: true); // Nowhere to write.
    await ctrl().choose(const PageRangeScope(2, 7), resolved('p2-b1', 2));
    expect(state().scope, isA<PageRangeScope>());
  });
}
