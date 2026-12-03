// The picker's options and what it hands back (task E1).
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shravya/src/import/document_picker.dart';

import 'files.dart';

final class _File extends PlatformFile {
  _File(this.name, this.uri, [this.bytes = const []]);

  @override
  final String name;
  @override
  final Uri uri;
  final List<int> bytes;

  @override
  get xFile => throw UnimplementedError(); // Type comes from PlatformFile.
  @override
  int? lengthSync() => bytes.length;
  @override
  Future<int?> length() async => bytes.length;
  @override
  Future<Uint8List> readAsBytes() async => Uint8List.fromList(bytes);
  @override
  Stream<Uint8List> readAsByteStream() =>
      Stream.value(Uint8List.fromList(bytes));
}

void main() {
  late Directory temp;
  FileType? pickedType;
  List<String>? extensions;
  var result = <PlatformFile>[];

  setUp(() {
    temp = tempDir();
    pickedType = null;
    extensions = null;
    result = [];
  });

  DocumentPicker picker() => FilePickerDocumentPicker(
    temp: temp,
    pickFiles: ({type = FileType.any, allowedExtensions}) async {
      pickedType = type;
      extensions = allowedExtensions;
      return result;
    },
  );

  test('asks for PDF, DOCX and TXT only', () async {
    await picker().pick();
    expect(pickedType, FileType.custom);
    expect(extensions, ['pdf', 'docx', 'txt']);
  });

  test('closed without a file gives null', () async {
    expect(await picker().pick(), isNull);
  });

  test('a local path is used as it is', () async {
    final path = write(tempDir(), 'Report.pdf', pdfHead);
    result = [_File('Report.pdf', Uri.file(path))];
    final f = (await picker().pick())!;
    expect(f.name, 'Report.pdf');
    expect(f.path, path);
    expect(f.temporary, isFalse);
  });

  test('a copy in the app folder is marked temporary', () async {
    final path = write(temp, 'cached.pdf', pdfHead);
    result = [_File('Report.pdf', Uri.file(path))];
    expect((await picker().pick())!.temporary, isTrue);
  });

  test('a file without a path is copied into the temp folder', () async {
    result = [
      _File('Notes.txt', Uri.parse('content://docs/1'), [104, 105]),
    ];
    final f = (await picker().pick())!;
    expect(f.name, 'Notes.txt');
    expect(f.temporary, isTrue);
    expect(p.isWithin(temp.path, f.path), isTrue);
    expect(File(f.path).readAsBytesSync(), [104, 105]);
  });
}
