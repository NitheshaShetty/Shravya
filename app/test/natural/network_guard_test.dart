// ST-29 B3: only the voice pack downloader goes online (the privacy
// policy's promise). Any other file in lib/ that opens a connection fails
// this test.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only downloader.dart opens network connections', () {
    final net = RegExp(
      r'\b(HttpClient|Socket|RawSocket|WebSocket|SecureSocket|HttpServer)\b'
      r"|package:http/|package:dio/|Uri\.https?\(",
    );
    final found = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final path = f.path.replaceAll(r'\', '/');
      if (path.endsWith('lib/src/natural/downloader.dart')) continue;
      final text = f
          .readAsLinesSync()
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');
      if (net.hasMatch(text)) found.add(path);
    }
    expect(found, isEmpty);
  });

  test('the downloader fetches only the catalog\'s release files', () {
    final text = File('lib/src/natural/downloader.dart').readAsStringSync();
    expect(text, contains('p.url(f)'));
    expect(text, isNot(contains('.postUrl(')));
    expect(text, isNot(contains('.openUrl(')));
  });
}
