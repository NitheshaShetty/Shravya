// Downloads voice packs (ST-29 spec 4.2, plan 3.2). The only code in the
// app that goes online (a test checks this): it fetches the pack files
// named in the catalog, nothing else, and sends nothing about the person
// or their documents.
//
// Each file goes to `<file>.part`, resumes from its size after a break
// (HTTP Range), and is renamed into place only when its size and SHA-256
// match the catalog. A pack is used only when every file is in place.
import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

import 'catalog.dart';
import 'pack_store.dart';

/// Why a download stopped.
enum DownloadProblem {
  /// No connection, or the server failed: try again later.
  network,

  /// Not enough free space: the pack's size plus [spareBytes].
  space,

  /// A file didn't match its checksum: it was removed.
  damaged,

  cancelled,
}

class DownloadFailed implements Exception {
  const DownloadFailed(this.problem, [this.detail]);
  final DownloadProblem problem;
  final String? detail;

  @override
  String toString() => 'DownloadFailed($problem, $detail)';
}

/// Free space kept besides the pack.
const spareBytes = 50 * 1000 * 1000;

/// Stops a download between two reads.
class DownloadCancel {
  bool _cancelled = false;
  bool get cancelled => _cancelled;
  void cancel() => _cancelled = true;
}

/// The free space where the packs go, in bytes; null when the phone
/// doesn't say.
typedef FreeSpace = Future<int?> Function();

/// The phone's own answer (`app.shravya/storage`).
Future<int?> phoneFreeSpace() async {
  try {
    final v = await const MethodChannel('app.shravya/storage')
        .invokeMethod<Object>('freeBytes');
    return v is int ? v : null;
  } on Object {
    return null;
  }
}

class PackDownloader {
  PackDownloader(
    this.store, {
    HttpClient Function()? client,
    FreeSpace? freeSpace,
    Uri Function(Pack pack, PackFile file)? url,
  }) : _client = client ?? HttpClient.new,
       _freeSpace = freeSpace ?? phoneFreeSpace,
       _url = url ?? ((p, f) => p.url(f));

  final PackStore store;
  final HttpClient Function() _client;
  final FreeSpace _freeSpace;
  final Uri Function(Pack pack, PackFile file) _url;

  /// The bytes still to download for [pack] (partial files count as
  /// downloaded).
  int remaining(Pack pack) {
    var n = 0;
    for (final f in pack.files) {
      final done = store.file(pack, f);
      if (done.existsSync() && done.lengthSync() == f.size) continue;
      final part = File('${done.path}.part');
      n += f.size - (part.existsSync() ? part.lengthSync() : 0);
    }
    return n;
  }

  /// Downloads what is missing of [pack]. [progress] gets the bytes done
  /// and the pack's size. Throws [DownloadFailed].
  Future<void> download(
    Pack pack, {
    void Function(int done, int total)? progress,
    DownloadCancel? cancel,
  }) async {
    final need = remaining(pack);
    if (need == 0 && store.installed(pack)) return;
    final free = await _freeSpace();
    if (free != null && free < need + spareBytes) {
      throw DownloadFailed(DownloadProblem.space, '${need + spareBytes}');
    }
    await store.dir(pack).create(recursive: true);
    var before = 0;
    for (final f in pack.files) {
      final target = store.file(pack, f);
      if (target.existsSync() && target.lengthSync() == f.size) {
        before += f.size;
        progress?.call(before, pack.size);
        continue;
      }
      final start = before;
      await _file(
        _url(pack, f),
        f,
        target,
        (got) => progress?.call(start + got, pack.size),
        cancel,
      );
      before += f.size;
    }
  }

  Future<void> _file(
    Uri url,
    PackFile f,
    File target,
    void Function(int got) progress,
    DownloadCancel? cancel,
  ) async {
    final part = File('${target.path}.part');
    var have = part.existsSync() ? part.lengthSync() : 0;
    if (have > f.size) {
      part.deleteSync();
      have = 0;
    }
    if (have < f.size) {
      have = await _fetch(url, part, have, f.size, progress, cancel);
    }
    progress(have);
    if (have != f.size || !await _matches(part.path, f.sha256)) {
      try {
        part.deleteSync();
      } on Object {
        // Gone already.
      }
      throw DownloadFailed(DownloadProblem.damaged, f.name);
    }
    await part.rename(target.path);
  }

  /// Appends to [part] from byte [have]; returns its new size.
  Future<int> _fetch(
    Uri url,
    File part,
    int have,
    int size,
    void Function(int got) progress,
    DownloadCancel? cancel,
  ) async {
    final client = _client()
      ..connectionTimeout = const Duration(seconds: 20)
      ..idleTimeout = const Duration(seconds: 20);
    IOSink? sink;
    try {
      var at = url;
      HttpClientResponse response;
      // Redirects are followed by hand, so the Range header goes along
      // (GitHub sends release files from another host).
      for (var hops = 0; ; hops++) {
        final request = await client.getUrl(at);
        request.followRedirects = false;
        if (have > 0) {
          request.headers.set(HttpHeaders.rangeHeader, 'bytes=$have-');
        }
        response = await request.close();
        if (response.isRedirect && hops < 5) {
          final next = response.headers.value(HttpHeaders.locationHeader);
          await response.drain<void>();
          if (next == null) throw const DownloadFailed(DownloadProblem.network);
          at = at.resolve(next);
          continue;
        }
        break;
      }
      if (response.statusCode == HttpStatus.ok) {
        have = 0; // The server sent the whole file.
      } else if (response.statusCode ==
          HttpStatus.requestedRangeNotSatisfiable) {
        await response.drain<void>();
        return have;
      } else if (response.statusCode != HttpStatus.partialContent) {
        await response.drain<void>();
        throw DownloadFailed(
          DownloadProblem.network,
          'HTTP ${response.statusCode}',
        );
      }
      sink = part.openWrite(mode: have == 0 ? FileMode.write : FileMode.append);
      var last = DateTime.now();
      await for (final chunk in response.timeout(const Duration(seconds: 30))) {
        if (cancel?.cancelled ?? false) {
          throw const DownloadFailed(DownloadProblem.cancelled);
        }
        sink.add(chunk);
        have += chunk.length;
        if (have > size) {
          throw const DownloadFailed(DownloadProblem.damaged, 'too long');
        }
        final now = DateTime.now();
        if (now.difference(last) > const Duration(milliseconds: 200)) {
          last = now;
          progress(have);
        }
      }
      return have;
    } on DownloadFailed {
      rethrow;
    } on Object catch (e) {
      throw DownloadFailed(DownloadProblem.network, '$e');
    } finally {
      await sink?.flush();
      await sink?.close();
      client.close(force: true);
    }
  }
}

/// Whether the file at [path] has the SHA-256 [hex] (worked out apart
/// from the screen: the model is 180 MB).
Future<bool> _matches(String path, String hex) =>
    Isolate.run(() => _sha256(path) == hex);

String _sha256(String path) {
  final out = _Sink();
  final input = sha256.startChunkedConversion(out);
  final f = File(path).openSync();
  try {
    final buffer = List<int>.filled(1 << 20, 0);
    while (true) {
      final n = f.readIntoSync(buffer);
      if (n == 0) break;
      input.add(n == buffer.length ? buffer : buffer.sublist(0, n));
    }
  } finally {
    f.closeSync();
  }
  input.close();
  return out.value.toString();
}

class _Sink implements Sink<Digest> {
  late Digest value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
