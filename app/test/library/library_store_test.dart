// ST-18 B1: `item.json` and the library read from the folders at start
// (plan 3.1).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya/src/library/library_store.dart';
import 'package:shravya/src/resume/kept_document.dart';
import 'package:shravya/src/start_from/scope_file.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

ImportReady readyOf(String id, {DocType type = DocType.pdf, int pages = 12}) =>
    ImportReady(
      ImportInfo(name: '$id.pdf', sizeBytes: 100, type: type, id: id),
      pages,
      2,
      null,
      300,
    );

Map<String, dynamic> mapJson({
  int pages = 120,
  String kind = 'approximate',
  String title = 'Q3 Product Spec',
  String language = 'en',
}) => {
  'title': title,
  'language': language,
  'pageKind': kind,
  'totals': {'pages': pages},
};

final added = DateTime.utc(2026, 12, 5, 10);

void main() {
  late Directory tmp;
  late ImportStore store;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('library_');
    store = ImportStore(tmp);
  });
  tearDown(() => tmp.delete(recursive: true));

  /// A library folder: map, ready.json and (unless [item] is false)
  /// item.json.
  Future<ImportFolder> item(
    String id, {
    Map<String, dynamic>? map,
    bool item = true,
    ItemInfo? info,
  }) async {
    final f = await store.create(id);
    await f.manifest.writeAsString(jsonEncode(map ?? mapJson()));
    await f.writeReady(readyOf(id));
    if (item) {
      await f.writeItem(
        info ?? ItemInfo(added: added, pages: 120, pageKind: PageKind.pdf),
      );
    }
    return f;
  }

  List<String> folders() => tmp.listSync().whereType<Directory>().map((d) {
    return d.uri.pathSegments.where((s) => s.isNotEmpty).last;
  }).toList()..sort();

  group('item.json', () {
    test('round trip', () async {
      final f = await store.create('a');
      final info = ItemInfo(
        added: added,
        pages: 120,
        pageKind: PageKind.approximate,
        mapTitle: 'Spec',
        language: 'hi',
        title: 'My spec',
        favourite: true,
        lastPlayed: DateTime.utc(2026, 12, 6, 8),
      );
      await f.writeItem(info);
      final back = (await f.readItem())!;
      expect(back.toJson(), info.toJson());
      expect(File('${f.itemFile.path}.tmp').existsSync(), isFalse);
    });

    test('bad or missing: nothing', () async {
      final f = await store.create('a');
      expect(await f.readItem(), isNull);
      await f.itemFile.writeAsString('{"added": 3');
      expect(await f.readItem(), isNull);
    });

    test('a new item takes the map facts', () async {
      final f = await store.create('a');
      await f.manifest.writeAsString(jsonEncode(mapJson()));
      final info = await f.newItem(readyOf('a'), added);
      expect(info.pages, 120);
      expect(info.pageKind, PageKind.approximate);
      expect(info.mapTitle, 'Q3 Product Spec');
      expect(info.language, 'en');
      expect(info.added, added);
      expect(info.title, isNull);
      expect(info.favourite, isFalse);
      expect(info.lastPlayed, isNull);
    });

    test('a map that cannot be read: what Ready showed', () async {
      final f = await store.create('a');
      await f.manifest.writeAsString('{}');
      final docx = await f.newItem(
        readyOf('a', type: DocType.docx, pages: 7),
        added,
      );
      expect(docx.pages, 7);
      expect(docx.pageKind, PageKind.approximate);
      expect(docx.language, 'unknown');
      final txt = await f.newItem(readyOf('a', type: DocType.txt), added);
      expect(txt.pageKind, PageKind.virtual);
    });
  });

  group('the shown title', () {
    LibraryItem of(ItemInfo info) =>
        LibraryItem(ready: readyOf('Annual.pdf'), info: info);
    final base = ItemInfo(added: added, pages: 1, pageKind: PageKind.pdf);

    test('the map title, else the file name, unless renamed', () {
      expect(of(base).title, 'Annual.pdf.pdf');
      final mapped = ItemInfo(
        added: added,
        pages: 1,
        pageKind: PageKind.pdf,
        mapTitle: 'Annual report',
      );
      expect(of(mapped).title, 'Annual report');
      expect(of(mapped.copyWith(title: 'Mine')).title, 'Mine');
    });
  });

  group('load at start', () {
    test('every finished folder is an item, with its files', () async {
      final a = await item('a');
      await item('b');
      await a.writeScope(const SectionOnlyScope('s3'));
      final place = SavedPlace(
        const Position(
          documentId: 'a',
          fingerprint: 'f',
          block: 'p6-b2',
          offset: 0,
          page: 6,
          section: 's3',
          updatedAt: '2026-12-06T00:00:00Z',
        ),
        const SectionOnlyScope('s3'),
      );
      await a.writePlace(place);
      final load = await store.load();
      final byId = {for (final i in load.items) i.id: i};
      expect(byId.keys, unorderedEquals(['a', 'b']));
      expect(byId['a']!.place, place);
      expect(byId['a']!.scope.toJson(), const SectionOnlyScope('s3').toJson());
      expect(byId['b']!.place, isNull);
      expect(byId['a']!.info.added, added);
    });

    test('unfinished and broken folders are removed', () async {
      await item('good');
      await store.create('half-read'); // An import never Ready.
      final noReady = await store.create('no-ready');
      await noReady.manifest.writeAsString('{}');
      final noMap = await store.create('no-map');
      await noMap.writeReady(readyOf('no-map'));
      final load = await store.load();
      expect(load.items.map((i) => i.id), ['good']);
      expect(folders(), ['good']);
    });

    test("ST-17's kept document gets an item.json", () async {
      final f = await item('kept', item: false);
      await store.keep('kept');
      final load = await store.load();
      expect(load.open?.id, 'kept');
      final info = (await f.readItem())!;
      expect(info.pages, 120);
      expect(info.mapTitle, 'Q3 Product Spec');
      // The day the folder was made: the map's date.
      expect(
        info.added.difference(DateTime.now()).inMinutes.abs(),
        lessThan(5),
      );
      expect(load.items.single.info.toJson(), info.toJson());
    });

    test('the open one is the one kept.json names', () async {
      await item('a');
      await item('b');
      await store.keep('b');
      expect((await store.load()).open?.id, 'b');
    });

    test('kept.json naming a removed folder: nothing open', () async {
      await item('a');
      await store.keep('gone');
      final load = await store.load();
      expect(load.open, isNull);
      expect(load.items, hasLength(1));
      expect(await store.keptId(), isNull);
    });

    test('sizes: every file in the folder', () async {
      final f = await item('a');
      await f.chunks.create();
      await File('${f.chunks.path}/0001.json').writeAsString('x' * 1000);
      final load = await store.load();
      final expected = f.dir
          .listSync(recursive: true)
          .whereType<File>()
          .fold<int>(0, (n, e) => n + e.lengthSync());
      expect(load.items.single.sizeBytes, expected);
      expect(load.items.single.sizeBytes, greaterThan(1000));
    });

    test('no imports folder: an empty library', () async {
      final load = await ImportStore(Directory('${tmp.path}/none')).load();
      expect(load.items, isEmpty);
      expect(load.open, isNull);
    });

    test('two imports of one file are two items', () async {
      await item('first');
      await item('second');
      expect((await store.load()).items, hasLength(2));
    });
  });
}
