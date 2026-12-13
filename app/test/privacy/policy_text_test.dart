// The policy's Markdown into blocks (ST-25 plan 3.2, task A2).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/privacy/policy_text.dart';

void main() {
  group('comments', () {
    test('one line and several lines are left out', () {
      final b = parsePolicy('<!-- note -->\nHello\n<!--\nmany\nlines\n-->\n');
      expect(b, hasLength(1));
      expect(b.single.plain, 'Hello');
    });

    test('a comment between paragraphs leaves both', () {
      final b = parsePolicy('One\n\n<!-- x -->\n\nTwo');
      expect(b.map((x) => x.plain), ['One', 'Two']);
    });
  });

  test('headings 1 to 3', () {
    final b = parsePolicy('# A\n## B\n### C');
    expect(b.map((x) => (x as PolicyHeading).level), [1, 2, 3]);
    expect(b.map((x) => x.plain), ['A', 'B', 'C']);
  });

  test('paragraph lines join; a blank line splits', () {
    final b = parsePolicy('one\ntwo\n\nthree');
    expect(b.map((x) => x.plain), ['one two', 'three']);
    expect(b, everyElement(isA<PolicyParagraph>()));
  });

  test('bullets; an indented line goes on with its bullet', () {
    final b = parsePolicy('Intro:\n\n- first\n  more\n- second\n\nAfter');
    expect(b.map((x) => x.runtimeType), [
      PolicyParagraph,
      PolicyBullet,
      PolicyBullet,
      PolicyParagraph,
    ]);
    expect(b[1].plain, 'first more');
    expect(b[2].plain, 'second');
  });

  test('bold spans', () {
    expect(policySpans('a **b** c **d**'), const [
      PolicySpan('a '),
      PolicySpan('b', bold: true),
      PolicySpan(' c '),
      PolicySpan('d', bold: true),
    ]);
    expect(policySpans('plain'), const [PolicySpan('plain')]);
  });

  test('the effective date', () {
    expect(
      policyEffective(parsePolicy('- **Effective:** 1 January 2027\n')),
      '1 January 2027',
    );
    expect(policyEffective(parsePolicy('No date here')), isNull);
  });

  group('the real policy', () {
    final md = File('assets/privacy_policy.md').readAsStringSync();
    final blocks = parsePolicy(md);

    test('parses with no notes, no marks and nothing unknown', () {
      final all = blocks.map((b) => b.plain).join('\n');
      expect(all, isNot(contains('<!--')));
      expect(all, isNot(contains('Facts checked')));
      expect(all, isNot(contains('**')));
      expect(all, isNot(contains('#')));
      for (final b in blocks) {
        if (b is PolicyParagraph) {
          expect(b.plain.startsWith('- '), isFalse, reason: b.plain);
        }
      }
    });

    test('the title, the sections and the header bullets', () {
      expect(blocks.first, isA<PolicyHeading>());
      expect((blocks.first as PolicyHeading).level, 1);
      expect(blocks.first.plain, 'Shravya privacy policy');
      final sections = [
        for (final b in blocks)
          if (b is PolicyHeading && b.level == 2) b.plain,
      ];
      expect(sections, contains('The short version'));
      expect(sections, contains("Your phone's backup"));
      expect(policyEffective(blocks), isNotNull);
    });
  });
}
