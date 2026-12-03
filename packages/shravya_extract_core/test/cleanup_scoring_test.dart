import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/corpus.dart';
import 'package:test/test.dart';

Block blk(String text, BlockRole role, [int n = 1]) => Block(
  id: 'p1-b$n',
  kind: BlockKind.paragraph,
  text: text,
  page: 1,
  section: null,
  role: role,
  continues: false,
);

void main() {
  test('E3: recall, precision, wrongly flagged words and hyphens', () {
    final r = CleanupReport()
      ..add(
        'x.pdf',
        (
          page: 1,
          flagged: [
            (text: 'Annual Report 2024', role: 'header'),
            (text: '12', role: 'pageNumber'),
            (text: 'www.example.org', role: 'footer'),
          ],
          hyphens: ['document', 'COVID-19', 'missing'],
        ),
        [
          blk('Annual Report 2024', BlockRole.header, 1),
          blk('A long document about COVID-19 cases.', BlockRole.body, 2),
          blk('Figure 3 shows data', BlockRole.footer, 3), // wrongly flagged
          blk('12', BlockRole.pageNumber, 4),
        ],
      );
    expect((r.expected, r.found), (3, 2));
    expect((r.flagged, r.correct), (3, 2));
    expect(r.wrongWords, 4);
    expect((r.hyphens, r.joined), (3, 2));
    expect(r.markdown(), contains('## Cleanup (ST-06)'));
  });
}
