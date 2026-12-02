import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/corpus.dart';
import 'package:test/test.dart';

Section sec(String id, String title, int level, int page) => Section(
  id: id,
  title: title,
  level: level,
  parent: null,
  startBlock: 'p$page-b1',
  startPage: page,
);

void main() {
  test('E3: titles match ignoring case, punctuation and added numbering', () {
    expect(titlesMatch('Introduction', '1. Introduction'), isTrue);
    expect(titlesMatch('CHAPTER I.', 'Chapter I'), isTrue);
    expect(
      titlesMatch(
        'Results and discussion of the findings',
        'Results and discussion of the finding',
      ),
      isTrue,
    );
    expect(titlesMatch('Methods', 'Results'), isFalse);
    expect(titlesMatch('CHAPTER LX.', 'CHAPTER LXI.'), isFalse);
    expect(
      titlesMatch(
        '7.2.2. Mobilising unaided by another person',
        'Mobilising unaided by another person',
      ),
      isTrue,
    );
    expect(
      titlesMatch(
        '2.1 Testing a model is not a one…',
        'Testing a model is not a one person, 30-minute task',
      ),
      isTrue,
    );
  });

  test('E3: recall, precision, pages, missing and extra', () {
    final s = scoreSections(
      const [
        ExpectedSection('Introduction', 1, 2),
        ExpectedSection('Scope', 2, 2),
        ExpectedSection('Methods', 1, 5),
        ExpectedSection('Results', 1, 9),
      ],
      [
        sec('s1', '1 Introduction', 1, 2),
        sec('s2', 'Scope', 2, 3), // wrong page
        sec('s3', 'Figure 2 caption', 1, 4), // extra
        sec('s4', 'Methods', 1, 5),
      ],
    );
    expect(s.found, 3);
    expect(s.recall, 0.75);
    expect(s.precision, 0.75);
    expect((s.pageChecked, s.pageOk), (3, 2));
    expect(s.missing, ['Results']);
    expect(s.extra, ['Figure 2 caption']);
  });

  test('E3: the level must match', () {
    final s = scoreSections(
      const [ExpectedSection('Scope', 2, null)],
      [sec('s1', 'Scope', 1, 1)],
    );
    expect(s.found, 0);
  });
}
