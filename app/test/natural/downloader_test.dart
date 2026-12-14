// ST-29 B2: the voice pack downloader, against a local server.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/natural/catalog.dart';
import 'package:shravya/src/natural/downloader.dart';
import 'package:shravya/src/natural/pack_store.dart';

/// Serves [files] by name; can stop after [breakAfter] bytes, ignore
/// Range, or redirect first.
class Server {
  Server(this.files);
  final Map<String, Uint8List> files;
  late HttpServer _http;
  int? breakAfter;
  bool ignoreRange = false;
  bool redirect = false;
  final ranges = <String?>[];
  int requests = 0;

  Future<void> start() async {
    _http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _http.listen(_serve);
  }

  Uri url(String name) => Uri.parse('http://127.0.0.1:${_http.port}/$name');

  Future<void> _serve(HttpRequest r) async {
    requests++;
    final name = r.uri.pathSegments.last;
    if (redirect && !r.uri.path.startsWith('/files/')) {
      r.response
        ..statusCode = HttpStatus.found
        ..headers.set(HttpHeaders.locationHeader, '/files/$name');
      await r.response.close();
      return;
    }
    final data = files[name];
    if (data == null) {
      r.response.statusCode = HttpStatus.notFound;
      await r.response.close();
      return;
    }
    final range = r.headers.value(HttpHeaders.rangeHeader);
    ranges.add(range);
    var from = 0;
    if (range != null && !ignoreRange) {
      from = int.parse(RegExp(r'bytes=(\d+)-').firstMatch(range)![1]!);
      if (from >= data.length) {
        r.response.statusCode = HttpStatus.requestedRangeNotSatisfiable;
        await r.response.close();
        return;
      }
      r.response.statusCode = HttpStatus.partialContent;
    }
    final body = data.sublist(from);
    final stop = breakAfter;
    if (stop != null && stop < body.length) {
      // Sends part, then drops the connection.
      final socket = await r.response.detachSocket(writeHeaders: false);
      socket.write(
        'HTTP/1.1 ${from > 0 ? 206 : 200} OK\r\n'
        'Content-Length: ${body.length}\r\n\r\n',
      );
      socket.add(body.sublist(0, stop));
      await socket.flush();
      await socket.close();
      return;
    }
    r.response.contentLength = body.length;
    r.response.add(body);
    await r.response.close();
  }

  bool _stopped = false;

  Future<void> stop() async {
    if (_stopped) return;
    _stopped = true;
    await _http.close(force: true);
  }
}

Uint8List bytes(int n, [int seed = 1]) =>
    Uint8List.fromList([for (var i = 0; i < n; i++) (i * 31 + seed) & 0xff]);

String hash(Uint8List b) => sha256.convert(b).toString();

void main() {
  late Directory dir;
  late PackStore store;
  late Server server;
  final a = bytes(300000);
  final b = bytes(5000, 7);
  final pack = Pack(
    id: 'test-1',
    kind: PackKind.rasa,
    credit: 'test',
    files: [
      PackFile('model.onnx', a.length, hash(a)),
      PackFile('tokens.txt', b.length, hash(b)),
    ],
  );

  PackDownloader downloader({int? free = 1 << 40}) => PackDownloader(
    store,
    freeSpace: () async => free,
    url: (p, f) => server.url(f.name),
  );

  // flutter_test answers every request with 400; this test talks to its
  // own local server.
  setUpAll(() => HttpOverrides.global = null);

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('packs');
    store = PackStore(Directory('${dir.path}/voices'));
    server = Server({'model.onnx': a, 'tokens.txt': b});
    await server.start();
  });

  tearDown(() async {
    await server.stop();
    dir.deleteSync(recursive: true);
  });

  test('downloads every file, checked, and the pack is installed', () async {
    final seen = <int>[];
    await downloader().download(pack, progress: (d, _) => seen.add(d));
    expect(store.installed(pack), isTrue);
    expect(store.file(pack, pack.files[0]).readAsBytesSync(), a);
    expect(seen.last, pack.size);
    expect(
      dir.listSync(recursive: true).where((e) => e.path.endsWith('.part')),
      isEmpty,
    );
  });

  test('follows a redirect and keeps the place', () async {
    server.redirect = true;
    await downloader().download(pack);
    expect(store.installed(pack), isTrue);
  });

  test('a broken download goes on from where it stopped', () async {
    server.breakAfter = 100000;
    await expectLater(
      downloader().download(pack),
      throwsA(isA<DownloadFailed>()),
    );
    expect(store.installed(pack), isFalse);
    final part = File('${store.file(pack, pack.files[0]).path}.part');
    expect(part.lengthSync(), 100000);
    expect(downloader().remaining(pack), pack.size - 100000);

    server.breakAfter = null;
    await downloader().download(pack);
    expect(server.ranges, contains('bytes=100000-'));
    expect(store.installed(pack), isTrue);
    expect(store.file(pack, pack.files[0]).readAsBytesSync(), a);
  });

  test('a server that ignores the place sends it all again', () async {
    server.breakAfter = 100000;
    await expectLater(
      downloader().download(pack),
      throwsA(isA<DownloadFailed>()),
    );
    server
      ..breakAfter = null
      ..ignoreRange = true;
    await downloader().download(pack);
    expect(store.file(pack, pack.files[0]).readAsBytesSync(), a);
  });

  test('a file that doesn\'t match its checksum is removed', () async {
    server.files['tokens.txt'] = bytes(5000, 9);
    await expectLater(
      downloader().download(pack),
      throwsA(
        isA<DownloadFailed>().having(
          (e) => e.problem,
          'problem',
          DownloadProblem.damaged,
        ),
      ),
    );
    expect(store.installed(pack), isFalse);
    expect(store.file(pack, pack.files[1]).existsSync(), isFalse);
    // The good file stays: the next try only gets the bad one.
    expect(store.file(pack, pack.files[0]).existsSync(), isTrue);
  });

  test('not enough space: nothing is downloaded', () async {
    await expectLater(
      downloader(free: pack.size).download(pack),
      throwsA(
        isA<DownloadFailed>().having(
          (e) => e.problem,
          'problem',
          DownloadProblem.space,
        ),
      ),
    );
    expect(server.requests, 0);
  });

  test('the phone not saying its free space doesn\'t stop it', () async {
    await downloader(free: null).download(pack);
    expect(store.installed(pack), isTrue);
  });

  test('cancel stops it and keeps what came', () async {
    final cancel = DownloadCancel()..cancel();
    await expectLater(
      downloader().download(pack, cancel: cancel),
      throwsA(
        isA<DownloadFailed>().having(
          (e) => e.problem,
          'problem',
          DownloadProblem.cancelled,
        ),
      ),
    );
    expect(store.installed(pack), isFalse);
  });

  test('no server: a network problem', () async {
    final gone = server.url('');
    await server.stop();
    final d = PackDownloader(
      store,
      freeSpace: () async => 1 << 40,
      url: (p, f) => gone.resolve(f.name),
    );
    await expectLater(
      d.download(pack),
      throwsA(
        isA<DownloadFailed>().having(
          (e) => e.problem,
          'problem',
          DownloadProblem.network,
        ),
      ),
    );
  });

  test('remove frees the space', () async {
    await downloader().download(pack);
    expect(store.used(pack), pack.size);
    await store.remove(pack);
    expect(store.installed(pack), isFalse);
    expect(store.used(pack), 0);
  });

  test('the catalog\'s URLs point at the project\'s release', () {
    final u = rasaPack.url(rasaPack.files.first);
    expect(
      '$u',
      'https://github.com/NitheshaShetty/Shravya/releases/download/voices-1/rasa-1.model.onnx',
    );
  });

  test('catalog: ids unique, every voice\'s pack listed', () {
    expect(
      naturalVoices.map((v) => v.id).toSet(),
      hasLength(naturalVoices.length),
    );
    expect(naturalVoices.every((v) => packs.contains(v.pack)), isTrue);
    expect(utf8.encode(naturalVoices.map((v) => v.name).join()), isNotEmpty);
    for (final p in packs) {
      expect(p.files.map((f) => f.name).toSet(), hasLength(p.files.length));
      expect(p.files.every((f) => f.sha256.length == 64), isTrue);
    }
  });
}
