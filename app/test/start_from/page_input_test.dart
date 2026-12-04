// The page-input check (ST-11 task A2).
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/start_from/page_input.dart';

void main() {
  test('a valid start page, with and without an end page', () {
    expect(checkPages('42', null, 120), const PagesOk(42));
    expect(checkPages('1', null, 120), const PagesOk(1));
    expect(checkPages('120', null, 120), const PagesOk(120));
    expect(checkPages('10', '25', 120), const PagesOk(10, 25));
    expect(checkPages('42', '42', 120), const PagesOk(42, 42));
    expect(checkPages('42', '120', 120), const PagesOk(42, 120));
  });

  test('spaces around a number are fine; leading zeros too', () {
    expect(checkPages(' 42 ', null, 120), const PagesOk(42));
    expect(checkPages('042', ' 070', 120), const PagesOk(42, 70));
  });

  test('an empty field gives no message', () {
    expect(checkPages('', null, 120), isA<PagesEmpty>());
    expect(checkPages('   ', null, 120), isA<PagesEmpty>());
    expect(checkPages('42', '', 120), isA<PagesEmpty>());
  });

  test('a start page outside 1 to N', () {
    for (final t in ['0', '121', '999999999999999999999999']) {
      final r = checkPages(t, null, 120);
      expect(r, isA<StartInvalid>(), reason: t);
      expect((r as StartInvalid).pageCount, 120);
    }
  });

  test('not a whole number', () {
    for (final t in ['-3', '+3', '4.5', '4,5', '4a', 'abc', '1e2', '٤']) {
      expect(checkPages(t, null, 120), isA<StartInvalid>(), reason: t);
    }
  });

  test('the start is checked before the end', () {
    expect(checkPages('0', '5', 120), isA<StartInvalid>());
    expect(checkPages('', 'x', 120), isA<PagesEmpty>());
  });

  test('an end page before the start, above N, or not a number', () {
    for (final t in ['41', '121', '0', 'x', '50.5']) {
      final r = checkPages('42', t, 120);
      expect(r, isA<EndInvalid>(), reason: t);
      expect((r as EndInvalid).start, 42);
      expect(r.pageCount, 120);
    }
  });

  test('a one-page document', () {
    expect(checkPages('1', '1', 1), const PagesOk(1, 1));
    expect(checkPages('2', null, 1), isA<StartInvalid>());
  });
}
