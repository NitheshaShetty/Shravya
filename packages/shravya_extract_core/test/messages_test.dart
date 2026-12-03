import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:test/test.dart';

/// ST-07 C1: every code and verdict has a plain message.
void main() {
  const jargon = ['pdfium', 'zip', 'xml', 'encoding', 'isolate', 'parse'];

  void plain(UserMessage m) {
    final all = '${m.title} ${m.what} ${m.todo ?? ''}'.toLowerCase();
    for (final w in jargon) {
      expect(all, isNot(contains(w)), reason: '${m.key} uses "$w"');
    }
    expect(m.title, isNotEmpty);
    expect(m.what, endsWith('.'));
    if (m.todo != null) expect(m.todo, endsWith('.'));
  }

  test('every error code has a message, except cancelled', () {
    for (final code in ExtractionErrors.all) {
      final m = messageFor(code);
      if (code == ExtractionErrors.cancelled) {
        expect(m, isNull);
        continue;
      }
      expect(m, isNotNull, reason: code);
      expect(m!.key, 'error.$code');
      plain(m);
    }
  });

  test('an unknown code still gets a message', () {
    expect(messageFor('pdf.somethingNew')!.title, 'Something went wrong');
  });

  test('verdict messages', () {
    expect(
      messageForVerdict(const ExtractionVerdict(VerdictKind.empty))!.key,
      'verdict.empty',
    );
    final scanned = messageForVerdict(
      const ExtractionVerdict(VerdictKind.scanned, textPages: 3),
    )!;
    expect(scanned.todo, 'You can listen to the 3 pages that have text.');
    expect(
      messageForVerdict(const ExtractionVerdict(VerdictKind.scanned))!.todo,
      isNull,
    );
    expect(
      messageForVerdict(const ExtractionVerdict(VerdictKind.unreadableText))!
          .key,
      'verdict.unreadableText',
    );
    expect(
      messageForVerdict(const ExtractionVerdict(VerdictKind.readable)),
      isNull,
    );
    // Blank pages alone are skipped without a word.
    expect(
      messageForVerdict(
        const ExtractionVerdict(VerdictKind.readable, blankPages: [2, 5]),
      ),
      isNull,
    );
    for (final k in VerdictKind.values) {
      final m = messageForVerdict(
        ExtractionVerdict(k, pictureOnlyPages: const [4], textPages: 1),
      );
      if (m != null) plain(m);
    }
  });

  test('picture pages are listed briefly', () {
    String what(List<int> pages) => messageForVerdict(
      ExtractionVerdict(VerdictKind.readable, pictureOnlyPages: pages),
    )!.what;
    expect(what([4]), 'Page 4 has no text to read.');
    expect(what([4, 9]), 'Pages 4 and 9 have no text to read.');
    expect(what([4, 9, 12]), 'Pages 4, 9 and 12 have no text to read.');
    expect(
      what([4, 9, 12, 13, 20]),
      'Pages 4, 9, 12 and 2 more have no text to read.',
    );
  });
}
