// The natural voices' engine (ST-29 plan 3.4): the same interface as the
// phone's speech engine, so reading doesn't know which one speaks.
//
// Each queued text is cut in pieces (pieces.dart). The maker makes them in
// order, a little ahead, into WAV files; the clip player plays them
// without gaps. Events: "started" at a text's first piece, a word at each
// piece and every [wordEvery] while it plays (from the time played), and
// "done" after its last piece.
import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../reading/speed.dart';
import '../voices/voice_engine.dart';
import 'catalog.dart';
import 'clip_player.dart';
import 'pieces.dart';
import 'synth_worker.dart';

/// How often the place is updated while a piece plays.
const wordEvery = Duration(milliseconds: 300);

/// How much speech is made ahead of what is playing.
const aheadPieces = 5;

/// The model is freed this long after speech stops.
const freeAfter = Duration(seconds: 60);

/// A model loaded early, when a document with a natural voice opens, is
/// freed this long after if nothing is read.
const warmFor = Duration(minutes: 5);

class _Text {
  _Text(this.text, this.volume, this.pieces);
  final String text;
  final double volume;
  final List<Piece> pieces;

  /// Pieces given to the maker.
  int made = 0;
}

/// The first pieces of the text Play will read, made before Play.
class _Premade {
  _Premade(this.voice, this.speed, this.text, this.pieces);
  final NaturalVoice voice;
  final double speed;
  final String text;
  final List<Piece> pieces;
  final made = <(int, String, MadeSpeech)>[];
  Future<void> done = Future.value();

  /// No more pieces are started.
  bool cancelled = false;

  /// Not used: pieces made after this are deleted.
  bool dropped = false;
}

/// How many pieces are made before Play (when they are under
/// [premadeLength] together).
const premadePieces = 3;

/// Enough speech made before Play: the pieces after it are made while
/// these play.
const premadeLength = Duration(seconds: 8);

class _Clip {
  _Clip(this.item, this.piece, this.length, this.path);
  final _Text item;
  final int piece;
  final Duration length;
  final String path;
}

class NaturalEngine implements VoiceEngine {
  NaturalEngine({
    required this.maker,
    required this.player,
    required this.speechDir,
    this.platform,
    bool Function(Pack pack)? installed,
  }) : installed = installed ?? ((_) => true) {
    player.events.listen(_onClip);
  }

  final SpeechMaker maker;
  final ClipPlayer player;

  /// Where the pieces' WAV files go while they wait to play.
  final Directory speechDir;

  /// For the speed's engine rate; null for this phone.
  final TargetPlatform? platform;

  /// Whether a pack is on the phone: only its voices are listed.
  final bool Function(Pack pack) installed;

  final _events = StreamController<SampleEvent>.broadcast();
  final _speech = StreamController<SpeechEvent>.broadcast();

  NaturalVoice? _voice;
  double _speed = 1;

  /// Bumped on every stop: work for an older run is dropped.
  int _run = 0;
  final _texts = Queue<_Text>();
  final _clips = <int, _Clip>{};
  int _ahead = 0;
  bool _making = false;
  /// The limit for the next piece while pieces grow after a start; null
  /// once they are full length.
  int? _limit = firstPieceLength;
  bool _sample = false;
  _Premade? _premade;
  Timer? _wordTimer;
  Timer? _freeTimer;
  _Clip? _now;
  int _file = 0;

  /// Speech made per second of work, per voice id: above 1, the phone
  /// keeps up (spec 4.3). Measured on every piece; recent ones count more.
  final factors = <String, double>{};
  final _measured = <String, int>{};

  /// How fast [voiceId] is made at the speed it was last used at (audio
  /// time over making time; below 1, it can't keep up), once measured on
  /// at least 3 pieces; null before.
  double? factorOf(String voiceId) =>
      (_measured[voiceId] ?? 0) >= 3 ? factors[voiceId] : null;

  @override
  Stream<SampleEvent> get events => _events.stream;

  @override
  Stream<SpeechEvent> get speech => _speech.stream;

  @override
  Future<List<RawVoice>> voices() async => [
    for (final v in naturalVoices)
      if (installed(v.pack)) naturalRawVoice(v),
  ];

  @override
  Future<RawVoice?> phoneDefault() async => null;

  @override
  Future<String?> defaultEngine() async => null;

  @override
  Future<void> speak(RawVoice voice, String text, {double? rate}) async {
    await prepare(voice, rate ?? engineRate(1, platform));
    _sample = true;
    await enqueue(text);
  }

  @override
  Future<void> prepare(RawVoice voice, double rate) async {
    await stop();
    _voice = voice.natural;
    final speed = speedOfRate(rate, platform);
    if (speed != _speed) {
      // Speech at another speed is made at another pace: measure again.
      factors.clear();
      _measured.clear();
    }
    _speed = speed;
    _limit = firstPieceLength;
    _freeTimer?.cancel();
  }

  @override
  Future<void> enqueue(String text, {double volume = 1}) async {
    if (_voice == null) return;
    final pre = _premade;
    _premade = null;
    if (pre != null) {
      final run = _run;
      if (_limit == firstPieceLength &&
          pre.voice.id == _voice?.id &&
          pre.speed == _speed &&
          pre.text == text) {
        // Made before Play: use what is ready, after the piece in the works.
        pre.cancelled = true;
        await pre.done;
        if (run == _run && !pre.dropped && pre.made.isNotEmpty) {
          return _usePremade(pre, volume);
        }
      }
      _drop(pre);
    }
    final pieces = piecesOf(text, first: _limit);
    _limit = _limitAfter(pieces.length, _limit);
    final item = _Text(text, volume, pieces);
    _texts.add(item);
    unawaited(_make(_run));
  }

  /// Makes pieces in order while fewer than [aheadPieces] wait to play.
  Future<void> _make(int run) async {
    if (_making) return;
    _making = true;
    try {
      while (run == _run && _ahead < aheadPieces) {
        final item = _texts.where((t) => t.made < t.pieces.length).firstOrNull;
        final empty = _texts.where((t) => t.pieces.isEmpty && t.made == 0);
        final voice = _voice;
        if (voice == null) return;
        _Text? target;
        int piece;
        String text;
        // A text with nothing to say still starts and ends, in its turn.
        final e = empty.firstOrNull;
        if (e != null && (item == null || _before(e, item))) {
          target = e;
          piece = 0;
          text = '';
          e.made = 1;
        } else if (item != null) {
          target = item;
          piece = item.made++;
          text = item.pieces[piece].of(item.text);
        } else {
          return;
        }
        final n = _file++;
        final path = '${speechDir.path}/p$n.wav';
        _ahead++;
        final MadeSpeech made;
        try {
          speechDir.createSync(recursive: true);
          made = await maker.make(voice, text, _speed, path);
        } on Object {
          if (run == _run) {
            _ahead--;
            _failed();
          }
          return;
        }
        if (run != _run) {
          _delete(path);
          return;
        }
        _measure(voice, made);
        debugPrint('Shravya made p$n ${voice.id}: ${text.length} letters, '
            'plays ${made.length.inMilliseconds} ms, '
            'took ${made.took.inMilliseconds} ms');
        _clips[n] = _Clip(target, piece, made.length, path);
        await player.add(path, n);
      }
    } finally {
      _making = false;
      // A stop came while a piece was being made: the new run's texts
      // still need making.
      if (run != _run && _texts.isNotEmpty) unawaited(_make(_run));
    }
  }

  bool _before(_Text a, _Text b) {
    for (final t in _texts) {
      if (identical(t, a)) return true;
      if (identical(t, b)) return false;
    }
    return false;
  }

  void _measure(NaturalVoice voice, MadeSpeech made) {
    if (made.took.inMicroseconds <= 0 ||
        made.length < const Duration(seconds: 1)) {
      return;
    }
    final f = made.length.inMicroseconds / made.took.inMicroseconds;
    final old = factors[voice.id];
    factors[voice.id] = old == null ? f : old * 0.7 + f * 0.3;
    _measured[voice.id] = (_measured[voice.id] ?? 0) + 1;
  }

  void _onClip(ClipEvent e) {
    final clip = _clips[e.clip];
    if (clip == null) return;
    switch (e) {
      case ClipStarted():
        _now = clip;
        final item = clip.item;
        if (clip.piece == 0) {
          unawaited(player.setVolume(item.volume));
          _speech.add(const SpeechStarted());
          if (_sample) _events.add(const SampleStarted());
        }
        _word(clip, Duration.zero);
        _wordTimer?.cancel();
        _wordTimer = Timer.periodic(wordEvery, (_) {
          if (_now == clip) _word(clip, player.position);
        });
      case ClipEnded():
        _clips.remove(e.clip);
        _delete(clip.path);
        _ahead--;
        final item = clip.item;
        final last = clip.piece >= item.pieces.length - 1;
        if (_now == clip) {
          _now = null;
          _wordTimer?.cancel();
        }
        if (last) {
          if (_texts.isNotEmpty && identical(_texts.first, item)) {
            _texts.removeFirst();
          }
          _speech.add(const SpeechDone());
          if (_sample) {
            _sample = false;
            _events.add(const SampleDone());
          }
          if (_texts.isEmpty) _idle();
        }
        unawaited(_make(_run));
    }
  }

  /// A word event for [at] into [clip], from the share of it played.
  void _word(_Clip clip, Duration at) {
    final item = clip.item;
    if (item.pieces.isEmpty) return;
    final p = item.pieces[clip.piece];
    final share = clip.length.inMicroseconds == 0
        ? 0.0
        : (at.inMicroseconds / clip.length.inMicroseconds).clamp(0.0, 1.0);
    final offset = wordStart(
      item.text,
      p.start + ((p.end - p.start) * share).floor(),
    ).clamp(p.start, p.end);
    var end = offset;
    while (end < item.text.length && item.text[end] != ' ') {
      end++;
    }
    _speech.add(SpeechWord(item.text, offset, end));
  }

  void _failed() {
    final sample = _sample;
    unawaited(stop(cancelled: false));
    _speech.add(const SpeechFailed());
    if (sample) _events.add(const SampleFailed());
  }

  Future<void> _usePremade(_Premade pre, double volume) async {
    final item = _Text(pre.text, volume, pre.pieces)..made = pre.made.length;
    _limit = _limitAfter(pre.pieces.length, firstPieceLength);
    _texts.add(item);
    for (final (i, (n, path, made)) in pre.made.indexed) {
      _clips[n] = _Clip(item, i, made.length, path);
      _ahead++;
      await player.add(path, n);
    }
    unawaited(_make(_run));
  }

  /// The limit after [count] pieces that started at [limit].
  static int? _limitAfter(int count, int? limit) {
    for (var i = 0; i < count && limit != null; i++) {
      limit = nextLimit(limit);
      if (limit >= pieceLength) limit = null;
    }
    return limit;
  }

  void _drop(_Premade pre) {
    pre
      ..cancelled = true
      ..dropped = true;
    for (final (_, path, _) in pre.made) {
      _delete(path);
    }
    pre.made.clear();
  }

  /// Makes the first pieces of [text], the text Play will read, at [rate]
  /// with [voice], so Play starts with speech already made (ST-29 D2).
  /// Anything else read first drops them.
  Future<void> premake(NaturalVoice voice, double rate, String text) async {
    final speed = speedOfRate(rate, platform);
    final old = _premade;
    if (old != null &&
        old.voice.id == voice.id &&
        old.speed == speed &&
        old.text == text) {
      return;
    }
    if (old != null) _drop(old);
    _premade = null;
    if (_texts.isNotEmpty || _clips.isNotEmpty) return;
    final pre = _Premade(
      voice,
      speed,
      text,
      piecesOf(text, first: firstPieceLength),
    );
    _premade = pre;
    pre.done = () async {
      var total = Duration.zero;
      for (final piece in pre.pieces.take(premadePieces)) {
        if (pre.cancelled || total >= premadeLength) return;
        final n = _file++;
        final path = '${speechDir.path}/p$n.wav';
        try {
          speechDir.createSync(recursive: true);
          final made = await maker.make(voice, piece.of(text), speed, path);
          if (pre.dropped) {
            _delete(path);
            return;
          }
          _measure(voice, made);
          debugPrint('Shravya made p$n ${voice.id} before Play: '
              '${piece.end - piece.start} letters, '
              'plays ${made.length.inMilliseconds} ms, '
              'took ${made.took.inMilliseconds} ms');
          pre.made.add((n, path, made));
          total += made.length;
        } on Object {
          _delete(path);
          return;
        }
      }
    }();
    await pre.done;
  }

  /// Loads [voice]'s model before Play, so the first words come soon.
  Future<void> warm(NaturalVoice voice) async {
    final speaking = _texts.isNotEmpty || _clips.isNotEmpty;
    if (!speaking) {
      _freeTimer?.cancel();
      _freeTimer = Timer(warmFor, () => unawaited(maker.free()));
    }
    try {
      await maker.load(voice);
    } on Object catch (e) {
      // Play loads it again and says so if it fails.
      debugPrint('Shravya warm: $e');
    }
  }

  void _idle() {
    _freeTimer?.cancel();
    _freeTimer = Timer(freeAfter, () => unawaited(maker.free()));
  }

  void _delete(String path) {
    try {
      File(path).deleteSync();
    } on Object {
      // Already gone.
    }
  }

  @override
  Future<void> stop({bool cancelled = true}) async {
    final was = _texts.isNotEmpty || _clips.isNotEmpty;
    _run++;
    _texts.clear();
    _ahead = 0;
    _now = null;
    _wordTimer?.cancel();
    for (final c in _clips.values) {
      _delete(c.path);
    }
    _clips.clear();
    await player.clear();
    if (was) {
      if (cancelled) _speech.add(const SpeechCancelled());
      if (_sample && cancelled) _events.add(const SampleDone());
      _idle();
    }
    _sample = false;
  }
}

/// The [RawVoice] for a natural voice (spec 4.1).
RawVoice naturalRawVoice(NaturalVoice v) =>
    RawVoice(id: v.id, engineName: v.name, locale: v.locale, natural: v);
