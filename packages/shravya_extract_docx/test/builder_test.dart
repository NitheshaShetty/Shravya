import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:test/test.dart';
import 'package:xml/xml.dart';

import 'support/docx_builder.dart';

void main() {
  test('the builder writes a readable DOCX', () {
    final bytes = buildDocx(
      p('Hello', style: 'Heading1') +
          p('World.') +
          table([
            row(['a', 'b', 'c']),
          ]) +
          para(run('Box host') + textBox([p('In a box')])),
      title: 'T',
    );
    final zip = ZipDecoder().decodeBytes(bytes);
    for (final part in [
      '[Content_Types].xml',
      'word/document.xml',
      'word/styles.xml',
      'word/numbering.xml',
      'docProps/core.xml',
    ]) {
      final f = zip.findFile(part);
      expect(f, isNotNull, reason: part);
      XmlDocument.parse(utf8.decode(f!.content)); // well-formed
    }
  });
}
