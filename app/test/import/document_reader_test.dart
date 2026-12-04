// Real reading into an import folder (task E2). Runs the extractors in
// their background isolates, as the app does.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shravya/src/import/document_reader.dart';
import 'package:shravya/src/import/import_message.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya/src/preview/listening_time.dart';
import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract/shravya_extract.dart';

import 'files.dart';

void main() {
  late ExtractorDocumentReader reader;
  late ImportStore store;

  setUpAll(() => reader = ExtractorDocumentReader());
  tearDownAll(() => reader.close());
  setUp(() => store = ImportStore(Directory(p.join(tempDir().path, 'i'))));

  var n = 0;
  Future<(ImportFolder, StoreSink, ExtractionInput)> prepare(
    String from,
    DocType type, {
    String? pasted,
  }) async {
    final id = '00000000-0000-4000-8000-${(++n).toString().padLeft(12, '0')}';
    final folder = await store.create(id);
    await store.bringIn(folder, from, type.extension);
    final sink = StoreSink(folder, CancelToken(), pastedTitle: pasted);
    final input = ExtractionInput(
      path: folder.source(type.extension).path,
      fileName: pasted == null ? p.basename(from) : '$pasted.txt',
      documentId: id,
    );
    return (folder, sink, input);
  }

  /// Reads the folder back and checks it against the ST-01 contract.
  Map<String, dynamic> checkOnDisk(ImportFolder folder) {
    final json =
        jsonDecode(folder.manifest.readAsStringSync()) as Map<String, dynamic>;
    expect(validateStructure(ContractKind.manifest, json), isEmpty);
    final chunks = [
      for (final f
          in folder.chunks.listSync().whereType<File>().toList()
            ..sort((a, b) => a.path.compareTo(b.path)))
        jsonDecode(f.readAsStringSync()) as Map<String, dynamic>,
    ];
    expect(chunks, isNotEmpty);
    for (final c in chunks) {
      expect(validateStructure(ContractKind.textChunk, c), isEmpty);
    }
    final errors = validateDocument(
      Manifest.fromJson(json),
      chunks.map(TextChunk.fromJson).toList(),
    );
    expect(errors, isEmpty);
    return json;
  }

  for (final (path, type) in [
    (corpusPdf, DocType.pdf),
    (corpusDocx, DocType.docx),
    (corpusTxt, DocType.txt),
  ]) {
    test('${type.name}: map and chunks on disk pass ST-01', () async {
      final (folder, sink, input) = await prepare(path, type);
      final result = await reader.read(type, input, sink, cancel: sink.cancel);
      expect(sink.failure, isNull);
      final json = checkOnDisk(folder);
      expect(json['documentId'], input.documentId);
      expect(result.manifest.totals.pages, greaterThan(0));
      expect(result.verdict.kind, VerdictKind.readable);
      // ST-10 B1: the sink counts the spoken words of what it wrote.
      var onDisk = 0;
      for (final f in folder.chunks.listSync().whereType<File>()) {
        final chunk = TextChunk.fromJson(
          jsonDecode(f.readAsStringSync()) as Map<String, dynamic>,
        );
        onDisk += spokenWordsIn(chunk.blocks);
      }
      expect(sink.spokenWords, onDisk);
      expect(sink.spokenWords, greaterThan(100));
    }, timeout: const Timeout(Duration(minutes: 2)));
  }

  test('pasted text is marked pasted, with its title', () async {
    final dir = tempDir();
    final from = write(dir, 'x.txt', utf8.encode('My notes\n\nSome text.\n'));
    final (folder, sink, input) = await prepare(
      from,
      DocType.txt,
      pasted: 'My notes',
    );
    await reader.read(DocType.txt, input, sink, cancel: sink.cancel);
    final json = checkOnDisk(folder);
    expect((json['source'] as Map)['format'], 'pasted');
    expect(json['title'], 'My notes');
  });

  Future<String> errorCode(String from, DocType type) async {
    final (folder, sink, input) = await prepare(from, type);
    try {
      await reader.read(type, input, sink, cancel: sink.cancel);
    } on ExtractionException catch (e) {
      expect(folder.chunks.existsSync(), isFalse);
      expect(folder.manifest.existsSync(), isFalse);
      return e.code;
    }
    fail('no error');
  }

  test('a locked PDF gives pdf.encrypted', () async {
    // On Windows PDFium keeps its open error in the OS "last error" value,
    // which Dart resets before it is read, so a locked PDF counts as
    // damaged there. Phones and Linux keep it; the app never runs on
    // Windows. The Nord test (G3) checks the phone.
    expect(
      await errorCode(lockedPdf, DocType.pdf),
      Platform.isWindows
          ? ExtractionErrors.corrupted
          : ExtractionErrors.encrypted,
    );
  });

  test('a damaged DOCX gives docx.corrupted', () async {
    final bytes = File(corpusDocx).readAsBytesSync();
    final cut = write(
      tempDir(),
      'cut.docx',
      bytes.sublist(0, bytes.length ~/ 2),
    );
    expect(await errorCode(cut, DocType.docx), ExtractionErrors.docxCorrupted);
  });

  test('cancel stops reading and deletes the chunks', () async {
    final (folder, sink, input) = await prepare(corpusPdf, DocType.pdf);
    final watch = Stopwatch();
    final reading = reader.read(
      DocType.pdf,
      input,
      sink,
      cancel: sink.cancel,
      onProgress: (pr) {
        if (pr.page == 1) {
          watch.start();
          sink.cancel.cancel();
        }
      },
    );
    await expectLater(
      reading,
      throwsA(
        isA<ExtractionException>().having(
          (e) => e.code,
          'code',
          ExtractionErrors.cancelled,
        ),
      ),
    );
    expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
    expect(folder.chunks.existsSync(), isFalse);
    expect(folder.manifest.existsSync(), isFalse);
    expect(folder.source('pdf').existsSync(), isTrue);
  });

  test('a write that fails stops reading and is reported', () async {
    final (folder, sink, input) = await prepare(corpusTxt, DocType.txt);
    // A file where the chunks folder should be makes every chunk write fail.
    File(folder.chunks.path).writeAsStringSync('');
    await expectLater(
      reader.read(DocType.txt, input, sink, cancel: sink.cancel),
      throwsA(isA<ExtractionException>()),
    );
    expect(sink.failure, isNotNull);
    // Not "disk full", so the general message; disk full is mapped by
    // guardSpace (import_store_test.dart).
    expect(sink.failure!.message, ImportMessages.cantOpen);
  });
}
