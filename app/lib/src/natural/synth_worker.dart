// Makes speech with a natural voice, apart from the screen (ST-29 plan
// 3.4): a long-lived isolate holds one pack's model (sherpa-onnx) and
// writes each piece of speech to a WAV file.
import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import 'catalog.dart';
import 'hindi_phonemes.dart';
import 'spell_numbers.dart';

/// One piece of speech, written to a file.
class MadeSpeech {
  const MadeSpeech({required this.length, required this.took});

  /// How long the speech lasts.
  final Duration length;

  /// How long it took to make.
  final Duration took;
}

/// Makes speech. The real one runs sherpa-onnx in an isolate; tests use a
/// fake.
abstract class SpeechMaker {
  /// Makes [text] with [voice] at [speed] (1 is normal) into a WAV file at
  /// [path]. Text with nothing to say makes a short silence.
  Future<MadeSpeech> make(
    NaturalVoice voice,
    String text,
    double speed,
    String path,
  );

  /// Loads [voice]'s model now, so the first [make] doesn't wait for it.
  Future<void> load(NaturalVoice voice);

  /// Frees the model (it is loaded again on the next [make]).
  Future<void> free();
}

/// The real maker: [packsDir] holds one folder per pack.
class IsolateSpeechMaker implements SpeechMaker {
  IsolateSpeechMaker(this.packsDir, {this.threads = 4});

  final String packsDir;
  final int threads;

  Isolate? _isolate;
  SendPort? _send;
  Future<void>? _starting;
  final _replies = <int, Completer<Object?>>{};
  ReceivePort? _receive;
  int _next = 0;

  Future<void> _start() => _starting ??= () async {
    final receive = ReceivePort();
    _receive = receive;
    final ready = Completer<SendPort>();
    receive.listen((m) {
      if (m is SendPort) {
        ready.complete(m);
      } else if (m is List && m.length == 2 && m[0] is int) {
        _replies.remove(m[0])?.complete(m[1]);
      }
    });
    _isolate = await Isolate.spawn(
      _workerMain,
      receive.sendPort,
      debugName: 'speech',
    );
    _send = await ready.future;
  }();

  Future<Object?> _ask(Map<String, Object?> message) async {
    await _start();
    final id = _next++;
    final c = Completer<Object?>();
    _replies[id] = c;
    _send!.send([id, message]);
    return c.future;
  }

  @override
  Future<MadeSpeech> make(
    NaturalVoice voice,
    String text,
    double speed,
    String path,
  ) async {
    final r = await _ask({
      'op': 'make',
      'dir': '$packsDir/${voice.pack.id}',
      'pack': voice.pack.id,
      'kind': voice.pack.kind.name,
      'speaker': voice.speaker,
      'language': voice.locale.split(RegExp('[-_]')).first,
      'text': text,
      'speed': speed,
      'path': path,
      'threads': threads,
    });
    if (r is! Map) throw StateError('$r');
    return MadeSpeech(
      length: Duration(microseconds: r['us']! as int),
      took: Duration(microseconds: r['took']! as int),
    );
  }

  @override
  Future<void> load(NaturalVoice voice) async {
    final r = await _ask(_model(voice, {'op': 'load'}));
    if (r is! Map) throw StateError('$r');
  }

  Map<String, Object?> _model(NaturalVoice voice, Map<String, Object?> m) => {
    ...m,
    'dir': '$packsDir/${voice.pack.id}',
    'pack': voice.pack.id,
    'kind': voice.pack.kind.name,
    'threads': threads,
  };

  @override
  Future<void> free() async {
    final isolate = _isolate;
    if (isolate == null) return;
    await _starting;
    _isolate = null;
    _starting = null;
    _send = null;
    isolate.kill(priority: Isolate.immediate);
    _receive?.close();
    _receive = null;
    for (final c in _replies.values) {
      c.complete('freed');
    }
    _replies.clear();
  }
}

// --------------------------------------------------------- the isolate ---

void _workerMain(SendPort reply) {
  final port = ReceivePort();
  reply.send(port.sendPort);
  final worker = _Worker();
  port.listen((m) {
    final [id as int, message as Map] = m as List;
    try {
      reply.send([
        id,
        message['op'] == 'load' ? worker.load(message) : worker.make(message),
      ]);
    } on Object catch (e) {
      reply.send([id, 'error: $e']);
    }
  });
}

class _Worker {
  sherpa.OfflineTts? _tts;
  String? _pack;
  HindiPhonemes? _hindi;
  bool _bound = false;

  Map<String, int> load(Map m) {
    _load(m);
    return const {};
  }

  void _load(Map m) {
    if (_pack == m['pack']) return;
    _tts?.free();
    _tts = null;
    _hindi = null;
    if (!_bound) {
      sherpa.initBindings();
      _bound = true;
    }
    final dir = m['dir'] as String;
    final threads = m['threads'] as int;
    final kokoro = m['kind'] == PackKind.kokoro.name;
    _tts = sherpa.OfflineTts(
      sherpa.OfflineTtsConfig(
        model: sherpa.OfflineTtsModelConfig(
          vits: kokoro
              ? const sherpa.OfflineTtsVitsModelConfig()
              : sherpa.OfflineTtsVitsModelConfig(
                  model: '$dir/model.onnx',
                  tokens: '$dir/tokens.txt',
                ),
          kokoro: kokoro
              ? sherpa.OfflineTtsKokoroModelConfig(
                  model: '$dir/model.onnx',
                  voices: '$dir/voices.bin',
                  tokens: '$dir/tokens.txt',
                )
              : const sherpa.OfflineTtsKokoroModelConfig(),
          numThreads: threads,
        ),
      ),
    );
    if (kokoro) _hindi = _loadHindi(dir);
    _pack = m['pack'] as String;
  }

  Map<String, int> make(Map m) {
    final sw = Stopwatch()..start();
    _load(m);
    final tts = _tts!;
    final text = m['text'] as String;
    final speed = (m['speed'] as num).toDouble();
    final sid = m['speaker'] as int;
    Float32List samples;
    int rate;
    final hindi = _hindi;
    if (hindi != null) {
      final sounds = hindi.sentences(text);
      if (sounds.isEmpty) {
        (samples, rate) = (Float32List(0), tts.sampleRate);
      } else {
        final a = tts.generateWithConfig(
          text: '',
          config: sherpa.OfflineTtsGenerationConfig(
            sid: sid,
            speed: speed,
            phonemeCodepoints: [for (final s in sounds) s.runes.toList()],
          ),
        );
        (samples, rate) = (a.samples, a.sampleRate);
      }
    } else {
      // RASA makes a short noise after a final full stop (its card), and
      // skips digits: numbers are said as words first (ST-29 D2).
      final t = spellNumbers(
        text.trim().replaceAll(RegExp(r'[.।॥!?\s]+$'), ''),
        m['language'] as String? ?? '',
      );
      if (t.isEmpty) {
        (samples, rate) = (Float32List(0), tts.sampleRate);
      } else {
        final a = tts.generateWithConfig(
          text: t,
          config: sherpa.OfflineTtsGenerationConfig(
            sid: sid,
            speed: speed,
            extra: const {'emotion_id': rasaBookStyle},
          ),
        );
        (samples, rate) = (a.samples, a.sampleRate);
      }
    }
    // Nothing to say: a tenth of a second of silence keeps the order.
    if (samples.isEmpty) samples = Float32List(rate ~/ 10);
    writeWav(m['path'] as String, samples, rate);
    return {
      'us': samples.length * 1000000 ~/ rate,
      'took': sw.elapsedMicroseconds,
    };
  }
}

HindiPhonemes _loadHindi(String dir) {
  final symbols = <String>{};
  for (final l in File('$dir/tokens.txt').readAsLinesSync()) {
    final i = l.lastIndexOf(' ');
    if (i > 0) symbols.add(l.substring(0, i));
  }
  final english = <String, String>{};
  for (final l in File('$dir/lexicon-en.txt').readAsLinesSync()) {
    final i = l.indexOf(' ');
    if (i > 0) {
      english[l.substring(0, i)] = l.substring(i + 1).replaceAll(' ', '');
    }
  }
  return HindiPhonemes(english: (w) => english[w], symbols: symbols);
}

/// Writes mono [samples] (-1 to 1) as a 16-bit WAV file.
void writeWav(String path, Float32List samples, int rate) {
  final data = samples.length * 2;
  final b = ByteData(44 + data);
  void text(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      b.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  text(0, 'RIFF');
  b.setUint32(4, 36 + data, Endian.little);
  text(8, 'WAVE');
  text(12, 'fmt ');
  b.setUint32(16, 16, Endian.little);
  b.setUint16(20, 1, Endian.little); // PCM
  b.setUint16(22, 1, Endian.little); // mono
  b.setUint32(24, rate, Endian.little);
  b.setUint32(28, rate * 2, Endian.little);
  b.setUint16(32, 2, Endian.little);
  b.setUint16(34, 16, Endian.little);
  text(36, 'data');
  b.setUint32(40, data, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    final v = (samples[i].clamp(-1.0, 1.0) * 32767).round();
    b.setInt16(44 + i * 2, v, Endian.little);
  }
  File(path).writeAsBytesSync(b.buffer.asUint8List(), flush: true);
}
