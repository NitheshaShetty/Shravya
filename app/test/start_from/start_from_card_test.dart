// The "Start from" card's state (ST-11 task B2).
import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_document.dart';
import 'package:shravya/src/start_from/page_input.dart';
import 'package:shravya/src/start_from/start_from_card.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../import/fakes.dart';
import '../preview/sample.dart';

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('card_');
    await Directory('${tmp.path}/sample').create();
  });
  tearDown(() => tmp.delete(recursive: true));

  Future<ProviderContainer> open(
    PreviewDocument doc, {
    Duration pause = Duration.zero,
  }) async {
    final c = ProviderContainer(
      overrides: [
        importControllerProvider.overrideWith(
          () => FixedController(sampleReady(), []),
        ),
        importStoreProvider.overrideWithValue(ImportStore(tmp)),
        previewDocumentProvider.overrideWith((ref) => doc),
        cardPauseProvider.overrideWithValue(pause),
      ],
    );
    addTearDown(c.dispose);
    c.listen(startFromCardProvider, (_, _) {});
    await c.read(previewDocumentProvider.future);
    return c;
  }

  StartFromCard card(ProviderContainer c) =>
      c.read(startFromCardProvider.notifier);
  CardState state(ProviderContainer c) => c.read(startFromCardProvider);

  /// Waits until the card has resolved (or gave up).
  Future<CardResult> result(ProviderContainer c) async {
    for (var i = 0; i < 100 && state(c).result is CardWaiting; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    return state(c).result;
  }

  /// Waits until the end page has followed the start page.
  Future<void> ends(ProviderContainer c, String end) async {
    for (var i = 0; i < 100 && state(c).end != end; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    expect(state(c).end, end);
  }

  Map<String, dynamic> scopeOf(CardResult r) => (r as CardReady).scope.toJson();

  test('with sections: the Section tab and the first section', () async {
    final c = await open(sampleDoc());
    expect(state(c).tab, CardTab.section);
    expect(state(c).section, 's1');
    final r = await result(c) as CardReady;
    expect(r.resolved.start.block, 'p1-b2'); // The Overview heading.
  });

  test('without sections: the Page tab, nothing resolved yet', () async {
    final c = await open(sampleDoc(sections: false));
    expect(state(c).tab, CardTab.page);
    expect(state(c).section, isNull);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(state(c).result, isA<CardWaiting>());
  });

  test('section, then section only', () async {
    final c = await open(sampleDoc());
    card(c).chooseSection('s3');
    expect(scopeOf(await result(c)), {
      'schemaVersion': '1.0',
      'kind': 'startFrom',
      'target': {'type': 'section', 'section': 's3'},
    });
    card(c).setStop(true);
    final r = await result(c) as CardReady;
    expect(r.scope.toJson()['kind'], 'sectionOnly');
    expect(r.resolved.start.block, 'p6-b2');
    expect(r.resolved.endBlock, 'p8-b4'); // Before 4. Roadmap on page 9.
  });

  test('a page, then a range whose end follows the section', () async {
    final c = await open(sampleDoc());
    card(c).showTab(CardTab.page);
    card(c).typeStart('7');
    expect(scopeOf(await result(c))['target'], {'type': 'page', 'page': 7});
    card(c).setStop(true);
    await ends(c, '8'); // 3. Pricing ends on page 8.
    expect(scopeOf(await result(c)), {
      'schemaVersion': '1.0',
      'kind': 'pageRange',
      'startPage': 7,
      'endPage': 8,
    });
    card(c).typeStart('9'); // The end follows until the user types one.
    await ends(c, '10');
    card(c).typeEnd('12');
    card(c).typeStart('4');
    expect(state(c).end, '12');
    expect(card(c).pageCheck(), const PagesOk(4, 12));
  });

  test('without sections the end page is the last page', () async {
    final c = await open(sampleDoc(sections: false));
    card(c).typeStart('5');
    card(c).setStop(true);
    await ends(c, '12');
  });

  test('a start page with no text moves on, and says so', () async {
    final c = await open(sampleDoc());
    card(c).showTab(CardTab.page);
    card(c).typeStart('2');
    final r = await result(c) as CardReady;
    expect(r.resolved.start.page, 3);
    expect(r.resolved.skippedPages, [2]);
  });

  test('nothing to read from the start page on', () async {
    // Pages 1 to 3, where page 3 has only excluded text.
    final doc = PreviewDocument.memory(
      sampleDoc(pages: 3, sections: false).map,
      [
        TextChunk(
          schemaVersion: '1.1',
          documentId: sampleDoc().map.documentId,
          chunk: 1,
          firstPage: 1,
          lastPage: 3,
          blocks: [
            block(1, 1, 'Hello.'),
            block(3, 1, 'Header', role: BlockRole.header),
          ],
        ),
      ],
    );
    final c = await open(doc);
    card(c).typeStart('2');
    expect((await result(c) as CardNoTextFrom).page, 2);
    card(c).setStop(true);
    expect(await result(c), isA<CardNothing>()); // Pages 2 to 3.
  });

  test('bad input: waiting, no scope', () async {
    final c = await open(sampleDoc());
    card(c).showTab(CardTab.page);
    for (final t in ['', '0', '13', 'x']) {
      card(c).typeStart(t);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(state(c).result, isA<CardWaiting>(), reason: t);
    }
  });

  test('typing quickly resolves once, for the last input', () async {
    final c = await open(sampleDoc(), pause: const Duration(milliseconds: 60));
    card(c).showTab(CardTab.page);
    final seen = <CardResult>[];
    c.listen(startFromCardProvider, (_, s) {
      if (s.result is! CardWaiting) seen.add(s.result);
    });
    for (final t in ['1', '11', '1']) {
      card(c).typeStart(t);
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(seen, hasLength(1));
    expect(scopeOf(seen.single)['target'], {'type': 'page', 'page': 1});
  });

  test('choose keeps the scope in the preview', () async {
    final c = await open(sampleDoc());
    card(c).chooseSection('s4');
    card(c).setStop(true);
    await result(c);
    await card(c).choose();
    final settings = c.read(previewControllerProvider);
    expect(settings.scope.toJson()['kind'], 'sectionOnly');
    expect(settings.start!.block, 'p9-b2');
    expect(File('${tmp.path}/sample/scope.json').existsSync(), isTrue);
  });

  test('choose does nothing while waiting', () async {
    final c = await open(sampleDoc());
    card(c).showTab(CardTab.page);
    await card(c).choose();
    expect(c.read(previewControllerProvider).scope, isA<WholeScope>());
    unawaited(Future<void>.value());
  });
}
