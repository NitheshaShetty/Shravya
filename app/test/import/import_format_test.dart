// Sizes and names on the import screen (task F2).
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/l10n/app_localizations_en.dart';
import 'package:shravya/src/import/import_format.dart';

void main() {
  final l = AppLocalizationsEn();

  test('sizes', () {
    expect(formatSize(l, 0), '0 KB');
    expect(formatSize(l, 100), '1 KB');
    expect(formatSize(l, 512 * 1024), '512 KB');
    expect(formatSize(l, 1024 * 1024 - 1), '1.0 MB');
    expect(formatSize(l, (2.4 * 1024 * 1024).round()), '2.4 MB');
    expect(formatSize(l, (9.96 * 1024 * 1024).round()), '10 MB');
    expect(formatSize(l, 50 * 1024 * 1024), '50 MB');
  });

  group('middle ellipsis', () {
    bool upTo(int n, String s) => s.runes.length <= n;

    test('a name that fits is kept', () {
      expect(middleEllipsis('Book.pdf', (s) => upTo(20, s)), 'Book.pdf');
    });

    test('the extension and the last letters stay', () {
      final r = middleEllipsis(
        'Annual report of the society 2024.pdf',
        (s) => upTo(20, s),
      );
      expect(r, 'Annual repor…024.pdf');
      expect(r.runes.length, 20);
    });

    test('no extension', () {
      expect(
        middleEllipsis('abcdefghijklmnopqrstuvwxyz', (s) => upTo(10, s)),
        'abcdef…xyz',
      );
    });

    test('nothing fits: start dropped, end kept', () {
      expect(middleEllipsis('abcdefgh.docx', (s) => false), '…fgh.docx');
    });
  });
}
