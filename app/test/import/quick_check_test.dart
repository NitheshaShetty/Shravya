// Quick checks on real and made files (task C2, spec 4.4).
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/import/import_limits.dart';
import 'package:shravya/src/import/import_message.dart';
import 'package:shravya/src/import/quick_check.dart';

import 'files.dart';

void expectOk(String path, DocType type) {
  final r = quickCheck(path);
  expect(r, isA<QuickCheckOk>(), reason: path);
  expect((r as QuickCheckOk).type, type);
}

void expectProblem(String path, ImportMessage message) {
  final r = quickCheck(path);
  expect(r, isA<QuickCheckProblem>(), reason: path);
  expect((r as QuickCheckProblem).message, message);
}

void main() {
  group('corpus files', () {
    test('PDF, DOCX, TXT', () {
      expectOk(corpusPdf, DocType.pdf);
      expectOk(corpusDocx, DocType.docx);
      expectOk(corpusTxt, DocType.txt);
      expectOk(scannedPdf, DocType.pdf);
    });

    test('the size is reported', () {
      final r = quickCheck(corpusDocx);
      expect(r.sizeBytes, greaterThan(1000));
    });
  });

  group('wrong names: the content decides (ST-07 Q3)', () {
    test('a PDF named .docx, a DOCX named .pdf, text with no extension', () {
      final d = tempDir();
      expectOk(copyAs(d, corpusPdf, 'report.docx'), DocType.pdf);
      expectOk(copyAs(d, corpusDocx, 'report.pdf'), DocType.docx);
      expectOk(copyAs(d, corpusTxt, 'notes'), DocType.txt);
    });
  });

  group('refused', () {
    test('0 bytes: nothing to read', () {
      expectProblem(write(tempDir(), 'empty.pdf', []), ImportMessages.empty);
    });

    test('exactly 50 MB is accepted, one byte more is not', () {
      final d = tempDir();
      expectOk(sized(d, 'a.pdf', ImportLimits.maxBytes, pdfHead), DocType.pdf);
      final big = quickCheck(
        sized(d, 'b.pdf', ImportLimits.maxBytes + 1, pdfHead),
      );
      expect(big, isA<QuickCheckProblem>());
      big as QuickCheckProblem;
      expect(big.message, ImportMessages.tooLarge);
      expect(big.type, DocType.pdf);
      expect(big.sizeBytes, ImportLimits.maxBytes + 1);
    });

    test('pictures and other ZIP files', () {
      final d = tempDir();
      expectProblem(write(d, 'a.png', pngHead), ImportMessages.notSupported);
      expectProblem(write(d, 'a.jpg', jpegHead), ImportMessages.notSupported);
      expectProblem(
        write(d, 'a.docx', otherZip()),
        ImportMessages.notSupported,
      );
    });

    test('old .doc and a locked .docx (Q3)', () {
      expectProblem(
        write(tempDir(), 'old.doc', oleHead),
        ImportMessages.oldOrLockedWord,
      );
      expectProblem(lockedDocx, ImportMessages.oldOrLockedWord);
    });

    test('a file that is not there', () {
      expectProblem('${tempDir().path}/gone.pdf', ImportMessages.cantOpen);
    });
  });

  test('plain text with a .pdf name is text', () {
    expectOk(write(tempDir(), 'x.pdf', textHead), DocType.txt);
  });
}
