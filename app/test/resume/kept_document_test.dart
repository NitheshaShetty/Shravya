// ST-17 A1: the files that carry a document across a restart.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/import/import_message.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya/src/resume/kept_document.dart';
import 'package:shravya/src/start_from/scope_file.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

const id = 'doc-1';

ImportReady ready({ImportMessage? note}) => ImportReady(
  const ImportInfo(
    name: 'Q3 Product Spec.pdf',
    sizeBytes: 2048,
    type: DocType.pdf,
    id: id,
  ),
  12,
  5,
  note,
  2850,
);

Position at(String block, int offset) => Position(
  documentId: id,
  fingerprint: 'f',
  block: block,
  offset: offset,
  page: 6,
  section: 's3',
  updatedAt: '2026-12-06T00:00:00Z',
);

void main() {
  late Directory tmp;
  late ImportStore store;
  late ImportFolder folder;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('kept_');
    store = ImportStore(tmp);
    folder = await store.create(id);
  });
  tearDown(() => tmp.delete(recursive: true));

  Future<void> manifest() => folder.manifest.writeAsString('{}');

  List<String> names(Directory d) =>
      d
          .listSync()
          .map((e) => e.uri.pathSegments.where((s) => s.isNotEmpty).last)
          .toList()
        ..sort();

  group('ready.json', () {
    test('round trip, with the note', () async {
      final note = ImportMessage(
        'verdict.readable.picturePages',
        count: 11,
        pages: const [2],
      );
      await folder.writeReady(ready(note: note));
      final r = (await folder.readReady())!;
      expect(r.info.name, 'Q3 Product Spec.pdf');
      expect(r.info.sizeBytes, 2048);
      expect(r.info.type, DocType.pdf);
      expect(r.info.id, id);
      expect(r.info.pasted, isFalse);
      expect(r.pages, 12);
      expect(r.sections, 5);
      expect(r.spokenWords, 2850);
      expect(r.note, note);
    });

    test('no note, pasted, no type', () async {
      await folder.writeReady(
        const ImportReady(
          ImportInfo(name: 'Notes', sizeBytes: 10, id: id, pasted: true),
          1,
          0,
        ),
      );
      final r = (await folder.readReady())!;
      expect(r.note, isNull);
      expect(r.info.pasted, isTrue);
      expect(r.info.type, isNull);
    });

    test('a bad file, a missing file, another id: nothing', () async {
      expect(await folder.readReady(), isNull);
      await folder.readyFile.writeAsString('{"name": 3');
      expect(await folder.readReady(), isNull);
      await folder.readyFile.writeAsString('{"name": "x"}');
      expect(await folder.readReady(), isNull);
      final other = await store.create('doc-2');
      await other.writeReady(ready()); // Its id says doc-1.
      expect(await other.readReady(), isNull);
    });
  });

  group('place.json', () {
    test('round trip', () async {
      final place = SavedPlace(at('p6-b3', 33), const SectionOnlyScope('s3'));
      await folder.writePlace(place);
      expect(await folder.readPlace(), place);
      const end = PageRangeScope(4, 5);
      await folder.writePlace(SavedPlace(at('p5-b4', 0), end, finished: true));
      final back = (await folder.readPlace())!;
      expect(back.finished, isTrue);
      expect(back.scope.toJson(), end.toJson());
    });

    test('a bad file or a bad scope: nothing', () async {
      expect(await folder.readPlace(), isNull);
      await folder.placeFile.writeAsString('not json');
      expect(await folder.readPlace(), isNull);
      await folder.placeFile.writeAsString(
        '{"position": ${'{}'}, "scope": {"kind": "whole"}}',
      );
      expect(await folder.readPlace(), isNull);
    });

    test('clear', () async {
      await folder.writePlace(SavedPlace(at('p6-b2', 0), const WholeScope()));
      await folder.clearPlace();
      expect(await folder.readPlace(), isNull);
      await folder.clearPlace(); // None: nothing to do.
    });

    test('a write leaves no temporary file behind', () async {
      await folder.writePlace(SavedPlace(at('p6-b2', 0), const WholeScope()));
      await folder.writePlace(SavedPlace(at('p6-b3', 0), const WholeScope()));
      expect(names(folder.dir), ['place.json']);
    });
  });

  group('kept.json and start', () {
    test('keep, read, forget', () async {
      expect(await store.keptId(), isNull);
      await store.keep(id);
      expect(await store.keptId(), id);
      expect(names(tmp), [id, 'kept.json']);
      await store.forget();
      expect(await store.keptId(), isNull);
    });

    test('openKept: ready, scope and place', () async {
      await manifest();
      await folder.writeReady(ready());
      await folder.writeScope(const StartFromScope(PageTarget(4)));
      final place = SavedPlace(at('p6-b3', 33), const WholeScope());
      await folder.writePlace(place);
      await store.keep(id);
      final kept = (await store.openKept())!;
      expect(kept.id, id);
      expect(kept.ready.pages, 12);
      expect(kept.scope.toJson(), const StartFromScope(PageTarget(4)).toJson());
      expect(kept.place, place);
    });

    test('openKept: nothing played yet', () async {
      await manifest();
      await folder.writeReady(ready());
      await store.keep(id);
      final kept = (await store.openKept())!;
      expect(kept.place, isNull);
      expect(kept.scope, isA<WholeScope>());
    });

    test('openKept: no manifest, or no ready.json, or no folder', () async {
      await store.keep(id);
      await folder.writeReady(ready());
      expect(await store.openKept(), isNull); // No manifest.
      await folder.readyFile.delete();
      await manifest();
      expect(await store.openKept(), isNull); // No ready.json.
      await store.keep('gone');
      expect(await store.openKept(), isNull);
    });

    test('startUp keeps the kept folder and removes the rest', () async {
      await manifest();
      await folder.writeReady(ready());
      await store.keep(id);
      await store.create('left-over');
      final kept = await store.startUp();
      expect(kept?.id, id);
      expect(names(tmp), [id, 'kept.json']);
    });

    test('startUp with a broken kept document: everything removed', () async {
      await store.keep(id); // No manifest.
      await store.create('left-over');
      expect(await store.startUp(), isNull);
      expect(names(tmp), isEmpty);
    });
  });
}
