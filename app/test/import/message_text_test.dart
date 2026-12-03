// The string file keeps ST-07's words, and every message can be looked up
// (task D1, plan 4.4).
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/l10n/app_localizations_en.dart';
import 'package:shravya/src/import/import_message.dart';
import 'package:shravya/src/import/message_text.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';

void main() {
  final l = AppLocalizationsEn();

  MessageText core(UserMessage u) => MessageText(u.title, u.what, u.todo);

  test('every error code has the ST-07 words', () {
    for (final code in ExtractionErrors.all) {
      final u = messageFor(code);
      if (u == null) {
        expect(code, ExtractionErrors.cancelled);
        continue;
      }
      expect(messageText(l, ImportMessage.error(code)), core(u), reason: code);
    }
  });

  test('an unknown code gets the internal fault message', () {
    expect(
      messageText(l, ImportMessage.error('pdf.someday')),
      core(messageFor(ExtractionErrors.internal)!),
    );
    expect(
      messageText(l, const ImportMessage('no.such.key')),
      core(messageFor(ExtractionErrors.internal)!),
    );
  });

  test('every verdict has the ST-07 words', () {
    final verdicts = [
      const ExtractionVerdict(VerdictKind.empty),
      const ExtractionVerdict(VerdictKind.unreadableText),
      const ExtractionVerdict(VerdictKind.scanned),
      const ExtractionVerdict(VerdictKind.scanned, textPages: 1),
      const ExtractionVerdict(VerdictKind.scanned, textPages: 12),
      for (final pages in [
        [4],
        [4, 9],
        [4, 9, 12],
        [4, 9, 12, 20],
        [4, 9, 12, 20, 21, 22, 23, 24, 25, 26],
      ])
        ExtractionVerdict(VerdictKind.readable, pictureOnlyPages: pages),
    ];
    for (final v in verdicts) {
      expect(
        messageText(l, ImportMessage.verdict(v)!),
        core(messageForVerdict(v)!),
        reason: '$v',
      );
    }
    expect(
      ImportMessage.verdict(const ExtractionVerdict(VerdictKind.readable)),
      isNull,
    );
  });

  test('the import messages match spec 7', () {
    String full(ImportMessage m) {
      final t = messageText(l, m);
      return '${t.title} | ${t.body}';
    }

    expect(
      full(ImportMessages.notSupported),
      "Not a supported file | This file isn't a PDF, Word or text file.",
    );
    expect(
      full(ImportMessages.cantOpen),
      "Can't open this file | The app couldn't open this file. "
      'Try choosing it again.',
    );
    expect(
      full(ImportMessages.noSpace),
      'Not enough space | Your phone is out of space. '
      'Free some up and try again.',
    );
    expect(
      full(ImportMessages.oldOrLockedWord),
      'Old or protected Word file | This file is an older Word file (.doc) '
      'or is locked with a password. Open it in Word or Google Docs, remove '
      'any password, and save it as .docx.',
    );
  });
}
