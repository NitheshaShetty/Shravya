// Which failures offer Try again (ST-20 spec 4.4, plan 3.1, task A1).
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/import/import_message.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';

void main() {
  const kept = ImportInfo(name: 'a.pdf', sizeBytes: 10, id: 'x');
  const notKept = ImportInfo(name: 'a.pdf', sizeBytes: 10);

  group('isWorthRetrying', () {
    test('"Something went wrong" and "Not enough space"', () {
      expect(
        isWorthRetrying(ImportMessage.error(ExtractionErrors.internal)),
        isTrue,
      );
      expect(isWorthRetrying(ImportMessage.error('some.unknown.code')), isTrue);
      expect(isWorthRetrying(ImportMessages.noSpace), isTrue);
    });

    test('failures that would fail the same way', () {
      for (final code in [
        ExtractionErrors.encrypted,
        ExtractionErrors.docxEncrypted,
        ExtractionErrors.corrupted,
        ExtractionErrors.docxCorrupted,
        ExtractionErrors.tooLarge,
        ExtractionErrors.txtTooLarge,
        ExtractionErrors.unsupported,
        ExtractionErrors.docxLegacyDoc,
        ExtractionErrors.txtEncoding,
      ]) {
        expect(
          isWorthRetrying(ImportMessage.error(code)),
          isFalse,
          reason: code,
        );
      }
      for (final m in [
        ImportMessages.notSupported,
        ImportMessages.cantOpen,
        ImportMessages.oldOrLockedWord,
        ImportMessages.empty,
        ImportMessages.tooLarge,
        const ImportMessage('verdict.scanned', count: 2),
        const ImportMessage('verdict.unreadableText'),
      ]) {
        expect(isWorthRetrying(m), isFalse, reason: m.key);
      }
    });
  });

  group('canTryAgain', () {
    test('needs the kept copy', () {
      expect(ImportProblem(kept, ImportMessages.noSpace).canTryAgain, isTrue);
      expect(
        ImportProblem(notKept, ImportMessages.noSpace).canTryAgain,
        isFalse,
      );
    });

    test('not for a locked file', () {
      final m = ImportMessage.error(ExtractionErrors.encrypted);
      expect(ImportProblem(kept, m).canTryAgain, isFalse);
    });
  });

  test('Cancelled keeps the file', () {
    expect(const ImportCancelled(kept).info.id, 'x');
  });
}
