// The preview header's facts (ST-10 task B2, spec 4.2).
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/l10n/app_localizations_en.dart';
import 'package:shravya/src/preview/listening_time.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import 'maps.dart';

void main() {
  final l = AppLocalizationsEn();

  /// Words for [minutes] of listening.
  int words(double minutes) => (minutes * wordsPerMinute).round();

  test('listening time rounding', () {
    expect(listeningTime(l, 0), 'less than 1 min');
    expect(listeningTime(l, words(59 / 60)), 'less than 1 min');
    expect(listeningTime(l, words(1)), 'approx. 1 min');
    expect(listeningTime(l, words(25.4)), 'approx. 25 min');
    expect(listeningTime(l, words(59)), 'approx. 59 min');
    expect(listeningTime(l, words(59.6)), 'approx. 1 h');
    expect(listeningTime(l, words(60)), 'approx. 1 h');
    expect(listeningTime(l, words(190)), 'approx. 3 h 10 min');
    expect(listeningTime(l, words(192)), 'approx. 3 h 10 min');
    expect(listeningTime(l, words(193)), 'approx. 3 h 15 min');
  });

  test('pages by kind', () {
    expect(pageCount(l, map()), '120 pages');
    expect(pageCount(l, map(pages: 1)), '1 page');
    expect(
      pageCount(l, map(kind: PageKind.approximate, pages: 34)),
      'about 34 pages',
    );
    expect(
      pageCount(l, map(kind: PageKind.virtual, pages: 12)),
      '12 virtual pages',
    );
  });

  test('the header line', () {
    expect(
      headerLine(l, map(), words(190)),
      line('120 pages · 5 sections · approx. 3 h 10 min'),
    );
    expect(
      headerLine(l, map(sections: 1, pages: 3), words(4)),
      line('3 pages · 1 section · approx. 4 min'),
    );
    expect(
      headerLine(l, map(kind: PageKind.virtual, pages: 2, sections: 0), 10),
      line('2 virtual pages · less than 1 min'),
    );
  });

  test('only body blocks are spoken', () {
    Block b(String text, BlockRole role) => Block(
      id: 'p1-b1',
      kind: BlockKind.paragraph,
      text: text,
      page: 1,
      section: null,
      role: role,
      continues: false,
    );
    expect(
      spokenWordsIn([
        b('One two three.', BlockRole.body),
        b('  Four   five ', BlockRole.body),
        b('', BlockRole.body),
        b('Running header', BlockRole.header),
        b('12', BlockRole.pageNumber),
        b('[1] A reference.', BlockRole.reference),
      ]),
      5,
    );
  });
}

/// The header line as shown: each part keeps its words together.
String line(String plain) => plain.split(' · ').map(keepTogether).join(' · ');
