// Pass 2, first half (ST-04 plan 4.2, 4.3): decode the file in pieces, split
// it into lines, and turn lines into paragraph events for the paginator.
// Paragraphs are never held whole: text goes out line by line, so one huge
// paragraph still uses little memory.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:shravya_extract_core/shravya_extract_core.dart';

import 'decoders.dart';
import 'probe.dart';

/// What the paginator receives.
sealed class TextEvent {
  const TextEvent();
}

/// Text from one line, cleaned. Never empty or only spaces.
class LineText extends TextEvent {
  const LineText(this.text);
  final String text;
}

/// The end of a paragraph.
class ParagraphEnd extends TextEvent {
  const ParagraphEnd();
}

/// A form feed: the author's "new page" (spec 4.2, Q3).
class PageBreak extends TextEvent {
  const PageBreak();
}

/// Reads the file at [path] with pass 1's [probe] decision and calls
/// [onLine] for each line, without its line break. Calls and waits for
/// [onBytes] with the bytes read so far after each piece, so the caller can
/// send finished chunks and report progress. [piece] is the size of
/// each read; tests use small pieces.
Future<void> readLines(
  String path,
  ProbeResult probe,
  void Function(String line) onLine, {
  CancelToken? cancel,
  FutureOr<void> Function(int bytesRead)? onBytes,
  int piece = pieceBytes,
}) async {
  final decoder = ChunkDecoder(probe.encoding);
  final lines = <String>[];
  final splitter = const LineSplitter().startChunkedConversion(
    _ListSink(lines),
  );
  void deliver() {
    for (final l in lines) {
      onLine(l);
    }
    lines.clear();
  }

  final f = await File(path).open();
  try {
    if (probe.bomLength > 0) await f.setPosition(probe.bomLength);
    var read = probe.bomLength;
    while (true) {
      final bytes = await f.read(piece);
      if (bytes.isEmpty) break;
      read += bytes.length;
      splitter.add(decoder.add(bytes));
      deliver();
      await onBytes?.call(read);
      await cancel?.checkpoint();
    }
    splitter.add(decoder.close());
    splitter.close();
    deliver();
  } finally {
    await f.close();
  }
}

class _ListSink implements Sink<String> {
  _ListSink(this.out);
  final List<String> out;
  @override
  void add(String data) => out.add(data);
  @override
  void close() {}
}

/// Turns lines into [TextEvent]s by the paragraph [mode] (spec 4.2).
class ParagraphReader {
  ParagraphReader(this.mode, this.onEvent);

  final ParagraphMode mode;
  final void Function(TextEvent e) onEvent;

  /// Control characters dropped so far (spec 4.1).
  int droppedControls = 0;

  bool _open = false;

  void addLine(String line) {
    final parts = _clean(line).split('\f');
    for (var i = 0; i < parts.length; i++) {
      if (i > 0) {
        _end();
        onEvent(const PageBreak());
      }
      final part = parts[i];
      if (part.trim().isEmpty) {
        // A blank line ends the paragraph; an empty piece beside a form
        // feed does not.
        if (parts.length == 1) _end();
        continue;
      }
      onEvent(LineText(part));
      _open = true;
      if (mode == ParagraphMode.lines) _end();
    }
  }

  /// Ends the last paragraph at the end of the file.
  void close() => _end();

  void _end() {
    if (!_open) return;
    onEvent(const ParagraphEnd());
    _open = false;
  }

  /// Drops control characters other than tab and form feed, the delete
  /// character, and stray byte order marks.
  String _clean(String line) {
    var clean = true;
    for (final u in line.codeUnits) {
      if (_isDropped(u)) {
        clean = false;
        break;
      }
    }
    if (clean) return line;
    final out = StringBuffer();
    for (final u in line.codeUnits) {
      if (_isDropped(u)) {
        droppedControls++;
      } else {
        out.writeCharCode(u);
      }
    }
    return out.toString();
  }

  static bool _isDropped(int u) =>
      (u < 0x20 && u != 0x09 && u != 0x0C) || u == 0x7F || u == 0xFEFF;
}
