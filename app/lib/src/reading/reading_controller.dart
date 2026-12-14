// Reading a document aloud (ST-13 spec 4.3 to 4.6, plan 3.4): chunks are
// queued in the engine ahead of the one being spoken, and the engine's
// events become an ST-01 position.
import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show AppLifecycleListener;
import 'package:shravya_contracts/shravya_contracts.dart';

import '../background/media_controls.dart';
import '../natural/pack_state.dart';
import '../preview/preview_controller.dart';
import '../preview/preview_document.dart';
import '../resume/kept_document.dart';
import '../voices/choose_voice.dart';
import '../voices/sample.dart';
import '../voices/voice_engine.dart';
import '../voices/voice_info.dart';
import '../voices/voice_state.dart';
import '../player/player_screen.dart' show sectionIndex;
import 'chunk_feed.dart';
import 'speech_chunk.dart';
import 'speed.dart';

enum ReadingStatus { idle, starting, playing, paused, finished, failed }

/// A note about the natural voice while reading (ST-29).
enum ReadingNotice {
  /// It stopped; the phone's voice reads instead (spec 7).
  naturalStopped,

  /// It is made slower than it plays at this speed (spec 4.3).
  slow,
}

@immutable
class ReadingState {
  const ReadingState({
    this.status = ReadingStatus.idle,
    this.position,
    this.skipped,
    this.network = false,
    this.scope,
    this.movedTo,
    this.notice,
    this.slowAt,
    this.worksAt,
  });

  final ReadingStatus status;

  /// Where reading is (playing), or where it will go on (paused, failed).
  final Position? position;

  /// The last pages passed over for having no text (spec 4.6).
  final SkippedPages? skipped;

  /// The failure was a voice that needs the internet.
  final bool network;

  /// What is being read, for the finished message.
  final Scope? scope;

  /// The saved place no longer fitted and moved to this page (ST-17 spec
  /// 4.3.4): "Your place moved to page N."
  final int? movedTo;

  final ReadingNotice? notice;

  /// For [ReadingNotice.slow]: the speed it can't keep up at, and the
  /// highest speed that works.
  final double? slowAt;
  final double? worksAt;

  /// Playing, or about to.
  bool get active =>
      status == ReadingStatus.starting || status == ReadingStatus.playing;

  ReadingState copyWith({
    ReadingStatus? status,
    Position? position,
    SkippedPages? skipped,
    bool clearSkipped = false,
    bool? network,
    ReadingNotice? notice,
    double? slowAt,
    double? worksAt,
  }) => ReadingState(
    status: status ?? this.status,
    position: position ?? this.position,
    skipped: clearSkipped ? null : skipped ?? this.skipped,
    network: network ?? this.network,
    scope: scope,
    movedTo: movedTo,
    notice: notice ?? this.notice,
    slowAt: slowAt ?? this.slowAt,
    worksAt: worksAt ?? this.worksAt,
  );
}

/// How many chunks the engine holds ahead (plan 3.4).
const queuedChunks = 3;

/// The wait before a speed change restarts reading (spec 5).
final speedPauseProvider = Provider<Duration>(
  (ref) => const Duration(milliseconds: 250),
);

final readingProvider = NotifierProvider<ReadingController, ReadingState>(
  ReadingController.new,
);

class ReadingController extends Notifier<ReadingState> {
  /// Chunks given to the engine and not done yet; the first one is spoken.
  final _queue = Queue<SpeechChunk>();
  ChunkFeed? _feed;
  bool _feedDone = false;
  bool _filling = false;

  /// Bumped on every stop: work for an older run is dropped.
  int _run = 0;

  /// The engine may be speaking for this controller.
  bool _busy = false;

  /// The head chunk has started speaking.
  bool _headStarted = false;

  /// The last word's offset in the head chunk's text.
  int _word = 0;

  ResolvedScope? _resolved;
  Timer? _speedTimer;
  final _clock = Stopwatch()..start();
  int? _doneAt;

  // The sleep timer's fade (ST-19 plan 3.2).

  /// The volume of the next sentence, or null when it is time to stop.
  double? Function()? _level;

  /// The fade has begun: the engine gets one sentence at a time.
  bool _fading = false;

  /// Where the fade began: the place kept when it ends.
  Position? _fadeFrom;
  final _sentences = Queue<SpeechChunk>();

  // The sleep timer's "End of section" (ST-19 plan 3.3).
  bool _stopAtSectionEnd = false;

  /// The section of the last chunk spoken (an index, -1 before the first).
  int? _section;

  /// A later section's first chunk, kept back from the engine.
  SpeechChunk? _held;

  /// Called when the sleep timer's fade or section end paused reading.
  void Function()? onSlept;

  /// The time between each chunk's end and the next one's start, in ms
  /// (debug and profile builds, for the phone test).
  final gaps = <int>[];

  @override
  ReadingState build() {
    final id = ref.watch(readyImportIdProvider); // A new import: afresh.
    _endFade();
    _stopAtSectionEnd = false;
    final engine = ref.read(voiceEngineProvider);
    final sub = engine.speech.listen(_onEvent);
    // Reading goes on in the background (ST-15 plan 3.4), unless the media
    // service could not start: then it pauses, as before (ST-13 Q4).
    final media = ref.read(mediaControlsProvider);
    final listener = media.works ? null : AppLifecycleListener(onHide: pause);
    ref.listen(speedProvider, (_, _) => _speedChanged());
    // A new "Start from" choice replaces the place kept after Stop or a
    // restart (ST-17 spec 4.3.5).
    ref.listen(previewControllerProvider.select((p) => p.choices), (_, _) {
      if (!state.active && state.status != ReadingStatus.paused) {
        _resolved = null;
        state = const ReadingState();
      }
    });
    ref.onDispose(() {
      sub.cancel();
      listener?.dispose();
      _speedTimer?.cancel();
      if (_busy) unawaited(engine.stop());
      _busy = false;
      _run++;
    });
    // After a restart: idle (or finished) with the saved place (ST-17
    // plan 3.3).
    final kept = ref.read(openDocumentProvider);
    final place = kept?.place;
    if (id != null && kept?.id == id && place != null) {
      return ReadingState(
        status: place.finished ? ReadingStatus.finished : ReadingStatus.idle,
        position: place.position,
        scope: place.scope,
      );
    }
    return const ReadingState();
  }

  PreviewDocument? get _doc => ref.read(previewDocumentProvider).value;

  /// Play: resumes after a pause or a failure, else starts the kept scope
  /// (ST-11) from its start.
  Future<void> play() async {
    final s = state;
    if (s.active) return;
    if ((s.status == ReadingStatus.paused ||
            s.status == ReadingStatus.failed) &&
        s.position != null) {
      return startFrom(s.position!);
    }
    // Idle with a place (after Stop or a restart): go on from it, with its
    // scope (ST-17 plan 3.3).
    if (s.status == ReadingStatus.idle && s.position != null) {
      return _resume(s.position!, s.scope);
    }
    // Finished: the scope that was read, again from its start (Q5).
    if (s.status == ReadingStatus.finished && s.scope != null) {
      final r = await _resolve(s.scope!);
      if (r == null || !ref.mounted) return;
      _resolved = r.$2;
      state = ReadingState(status: ReadingStatus.starting, scope: r.$1);
      return _start(r.$2.start.block, r.$2.start.offset, fromScope: true);
    }
    final kept = await _keptScope();
    if (kept == null) return;
    final (scope, resolved) = kept;
    _resolved = resolved;
    state = ReadingState(status: ReadingStatus.starting, scope: scope);
    await _start(resolved.start.block, resolved.start.offset, fromScope: true);
  }

  /// [scope] resolved, or the whole document when it no longer fits (ST-17
  /// spec 5); null with no document.
  Future<(Scope, ResolvedScope)?> _resolve(Scope scope) async {
    final doc = _doc;
    if (doc == null) return null;
    final text = PreviewChunkSource(doc);
    try {
      return (scope, await resolveScope(doc.map, text, scope));
    } on Object {
      try {
        const whole = WholeScope();
        return (whole, await resolveScope(doc.map, text, whole));
      } on Object {
        state = ReadingState(status: ReadingStatus.failed, scope: scope);
        return null;
      }
    }
  }

  /// Reads from a kept [place] with its [scope] (ST-17 spec 4.3): the
  /// place is checked against the document with ST-01's rules; when it
  /// moved, the note says where to.
  Future<void> _resume(Position place, Scope? scope) async {
    final doc = _doc;
    if (doc == null) return;
    final r = await _resolve(scope ?? const WholeScope());
    if (r == null || !ref.mounted) return;
    var at = place;
    int? moved;
    try {
      final restored = await restorePosition(
        doc.map,
        PreviewChunkSource(doc),
        place,
      );
      at = restored.position;
      if (restored.step > 1) moved = at.page;
    } on Object {
      at = r.$2.start;
    }
    if (!ref.mounted) return;
    _resolved = r.$2;
    state = ReadingState(
      status: ReadingStatus.starting,
      position: at,
      scope: r.$1,
      movedTo: moved,
    );
    await _start(at.block, at.offset);
  }

  /// The text Play would read first, so a natural voice can make it
  /// before Play (ST-29 D2). It follows [play]'s choices and changes
  /// nothing; null while reading or when it can't be told.
  Future<String?> firstText() async {
    final doc = _doc;
    final s = state;
    if (doc == null || s.active) return null;
    final source = PreviewChunkSource(doc);
    try {
      ResolvedScope resolved;
      String? block;
      int? offset;
      final at = s.position;
      if ((s.status == ReadingStatus.paused ||
              s.status == ReadingStatus.failed) &&
          at != null) {
        resolved =
            _resolved ??
            await resolveScope(doc.map, source, const WholeScope());
        (block, offset) = (at.block, at.offset);
      } else if (s.status == ReadingStatus.idle && at != null) {
        resolved = await resolveScope(
          doc.map,
          source,
          s.scope ?? const WholeScope(),
        );
        final restored = await restorePosition(doc.map, source, at);
        (block, offset) = (restored.position.block, restored.position.offset);
      } else if (s.status == ReadingStatus.finished && s.scope != null) {
        resolved = await resolveScope(doc.map, source, s.scope!);
      } else {
        final settings = ref.read(previewControllerProvider);
        resolved =
            settings.resolved ??
            await resolveScope(doc.map, source, const WholeScope());
      }
      final feed = ChunkFeed.scope(
        source,
        doc.map,
        resolved,
        startBlock: block,
        startOffset: offset,
      );
      return (await feed.next())?.text;
    } on Object {
      return null;
    }
  }

  /// The kept scope (ST-11) and where it resolves, or null with no
  /// document; a scope that can't be resolved fails reading.
  Future<(Scope, ResolvedScope)?> _keptScope() async {
    final doc = _doc;
    if (doc == null) return null;
    final settings = ref.read(previewControllerProvider);
    final scope = settings.resolved == null
        ? const WholeScope()
        : settings.scope;
    try {
      final resolved =
          settings.resolved ??
          await resolveScope(doc.map, PreviewChunkSource(doc), scope);
      return (scope, resolved);
    } on Object {
      state = ReadingState(status: ReadingStatus.failed, scope: scope);
      return null;
    }
  }

  /// The scope being read, resolved; null before the first Play.
  ResolvedScope? get resolved => _resolved;

  /// Sets the scope being read without speaking (ST-16 plan 3.2): the next
  /// start reads to its end.
  void useScope(Scope scope, ResolvedScope resolved) {
    if (!ref.mounted) return;
    _resolved = resolved;
    state = ReadingState(
      status: state.status,
      position: state.position,
      skipped: state.skipped,
      network: state.network,
      scope: scope,
    );
  }

  /// Where reading would go on from: the start of the sentence being read,
  /// or the kept place when not playing (ST-16 "where you were").
  Position? get sentencePosition =>
      state.active ? _sentencePosition() : state.position;

  /// Moves the place without speaking (ST-14 spec 4.7): reading is left
  /// paused there, and Play goes on from it.
  Future<void> moveTo(Position position, {SkippedPages? skipped}) async {
    if (!ref.mounted) return;
    if (state.active) {
      _halt();
      unawaited(ref.read(voiceEngineProvider).stop());
    }
    var scope = state.scope;
    if (_resolved == null) {
      final kept = await _keptScope();
      if (kept == null || !ref.mounted) return;
      scope = kept.$1;
      _resolved = kept.$2;
    }
    state = ReadingState(
      status: ReadingStatus.paused,
      position: position,
      scope: scope,
      skipped: skipped,
    );
  }

  /// Ends reading as reaching the end of the scope does (ST-14 spec 4.7).
  Future<void> finishNow() async {
    if (!ref.mounted) return;
    final was = state.active;
    _finish();
    if (was) await ref.read(voiceEngineProvider).stop();
  }

  /// Reads from [position] to the end of the scope being read (ST-14 and
  /// ST-16 call this). A position mid-sentence starts at the sentence.
  Future<void> startFrom(Position position) async {
    final doc = _doc;
    if (doc == null) return;
    _endFade();
    _resolved ??= await resolveScope(
      doc.map,
      PreviewChunkSource(doc),
      const WholeScope(),
    );
    state = ReadingState(
      status: ReadingStatus.starting,
      position: position,
      scope: state.scope ?? const WholeScope(),
    );
    await _start(position.block, position.offset);
  }

  Future<void> _start(
    String block,
    int offset, {
    bool fromScope = false,
  }) async {
    final run = ++_run;
    final doc = _doc;
    final resolved = _resolved;
    final voice = await _voice();
    if (run != _run || !ref.mounted) return;
    if (doc == null || resolved == null || voice == null) {
      state = state.copyWith(status: ReadingStatus.failed);
      return;
    }
    await ref.read(sampleProvider.notifier).stop();
    _queue.clear();
    _sentences.clear();
    _held = null;
    _section = null;
    _headStarted = false;
    _feedDone = false;
    _doneAt = null;
    _busy = true;
    final engine = ref.read(voiceEngineProvider);
    try {
      await engine.prepare(voice.raw, engineRate(ref.read(speedProvider)));
    } on Object {
      if (run == _run && ref.mounted) _fail(voice.needsInternet);
      return;
    }
    if (run != _run || !ref.mounted) return;
    _feed = ChunkFeed.scope(
      PreviewChunkSource(doc),
      doc.map,
      resolved,
      startBlock: fromScope ? null : block,
      startOffset: fromScope ? null : offset,
    );
    await _fill(run);
  }

  Future<VoiceInfo?> _voice() async {
    final VoiceInfo? voice;
    try {
      voice = (await ref.read(documentVoiceProvider.future))?.voice;
    } on Object {
      return null;
    }
    if (ref.read(voicesProvider).value == null) {
      try {
        await ref.read(voicesProvider.future);
      } on Object {
        // No list: the voice as it is, or none.
      }
    }
    return _speaking = _instead(voice);
  }

  /// [voice], or the phone's best voice for the document when [voice] is a
  /// natural voice that stopped earlier.
  VoiceInfo? _instead(VoiceInfo? voice) {
    if (voice == null || !voice.natural) return voice;
    if (!ref.read(stoppedNaturalProvider).contains(voice.id)) return voice;
    final list = ref.read(voicesProvider).value;
    final doc = _doc;
    if (list == null || doc == null) return null;
    return chooseVoice(
      voices: [
        for (final v in list.voices)
          if (!v.natural) v,
      ],
      documentLanguage: doc.map.language,
      phoneDefault: list.phoneDefault,
      phoneLocale: ref.read(phoneLocaleProvider),
    ).voice;
  }

  /// The voice reading now; null before the first start.
  VoiceInfo? _speaking;

  /// Whether a natural voice reads, or will at a start under way: what
  /// [_voice] picks (the media bridge's silent sound).
  bool get readsNatural =>
      _instead(ref.read(documentVoiceProvider).value?.voice)?.natural ?? false;

  /// Voice and speed pairs already said to be too slow.
  final _slowSaid = <String>{};

  /// Says once if the natural voice can't keep up (spec 4.3).
  void _checkPace() {
    final v = _speaking;
    if (v == null || !v.natural) return;
    final f = ref.read(naturalEngineProvider)?.factorOf(v.id);
    if (f == null || f >= 0.95) return;
    final speed = ref.read(speedProvider);
    if (!_slowSaid.add('${v.id}@$speed')) return;
    // Audio shortens with speed, so the pace scales with it; a margin.
    final can = speed * f * 0.9;
    final works = speedSteps.lastWhere(
      (s) => s <= can,
      orElse: () => speedSteps.first,
    );
    state = state.copyWith(
      notice: ReadingNotice.slow,
      slowAt: speed,
      worksAt: works,
    );
  }

  /// Keeps [queuedChunks] chunks in the engine.
  Future<void> _fill(int run) async {
    if (_filling) return;
    _filling = true;
    try {
      while (run == _run &&
          !_feedDone &&
          _queue.length < (_fading ? 1 : queuedChunks)) {
        final SpeechChunk? c;
        try {
          c = await _next();
        } on Object {
          if (run == _run) _fail(false);
          return;
        }
        if (run != _run || !ref.mounted) return;
        if (c == null) {
          _feedDone = true;
          break;
        }
        if (_stopAtSectionEnd && _startsLaterSection(c)) {
          _held = c;
          if (_queue.isEmpty) _sleepAt(_position(c, 0));
          return;
        }
        final volume = _fading ? _level?.call() : 1.0;
        if (volume == null) {
          _sleepAt(_fadeFrom ?? _position(c, 0));
          return;
        }
        _queue.add(c);
        await ref.read(voiceEngineProvider).enqueue(c.text, volume: volume);
      }
      if (run == _run && _feedDone && _queue.isEmpty) _finish();
    } finally {
      _filling = false;
    }
  }

  /// The next chunk for the engine: one sentence during a fade.
  Future<SpeechChunk?> _next() async {
    if (_held case final held?) {
      _held = null;
      return held;
    }
    if (!_fading) return _feed!.next();
    if (_sentences.isEmpty) {
      final c = await _feed?.next();
      if (c == null) return null;
      _sentences.addAll(c.sentences);
    }
    return _sentences.removeFirst();
  }

  int _sectionOf(SpeechChunk c) =>
      sectionIndex(_doc!.map.sections, _position(c, 0));

  bool _startsLaterSection(SpeechChunk c) {
    final now = _queue.isEmpty ? _section : _sectionOf(_queue.last);
    return now != null && _sectionOf(c) > now;
  }

  /// "End of section" (ST-19 spec 4.5): reading pauses at the start of the
  /// section after the one being read.
  void setStopAtSectionEnd(bool on) {
    if (_stopAtSectionEnd == on) return;
    _stopAtSectionEnd = on;
    // A chunk kept back goes to the engine after all.
    if (!on && _held != null && state.active) unawaited(_fill(_run));
  }

  /// Whether a fade was asked for and has not ended.
  bool get fading => _level != null;

  /// Reads on from the next sentence with the volume [level] gives for each
  /// one; null pauses reading (ST-19 spec 4.4).
  void fadeOut(double? Function() level) {
    if (state.status == ReadingStatus.playing) _level = level;
  }

  /// The normal volume again, from the sentence being read.
  Future<void> stopFade() async {
    final at = _fading && state.active ? sentencePosition : null;
    _endFade();
    if (at != null) await startFrom(at);
  }

  /// Pauses now: the sentence at the end of a fade is too long.
  void sleepNow() {
    final at = _fadeFrom ?? sentencePosition;
    if (state.active && at != null) _sleepAt(at);
  }

  void _endFade() {
    _level = null;
    _fading = false;
    _fadeFrom = null;
    _sentences.clear();
  }

  /// The fade begins at [offset] (a sentence start) of the chunk being
  /// spoken. The status stays as it is.
  void _beginFade(int offset) {
    final at = _position(_queue.first, offset);
    _fading = true;
    _fadeFrom = at;
    _queue.clear(); // The old speech's last events are not for us.
    _headStarted = false;
    state = state.copyWith(position: at);
    unawaited(_start(at.block, at.offset));
  }

  void _sleepAt(Position at) {
    _halt();
    state = state.copyWith(status: ReadingStatus.paused, position: at);
    unawaited(ref.read(voiceEngineProvider).stop());
    onSlept?.call();
  }

  void _onEvent(SpeechEvent e) {
    if (!ref.mounted || !state.active || _queue.isEmpty) return;
    switch (e) {
      case SpeechStarted():
        if (_headStarted) return; // The head is already speaking.
        _headStarted = true;
        _word = 0;
        if (_doneAt != null && (kDebugMode || kProfileMode)) {
          gaps.add(_clock.elapsedMilliseconds - _doneAt!);
        }
        final head = _queue.first;
        state = state.copyWith(
          status: ReadingStatus.playing,
          position: _position(head, 0),
          skipped: head.skipped,
          clearSkipped: head.skipped == null,
          network: false,
        );
        _section = _sectionOf(head);
        if (_level != null && !_fading) _beginFade(0);
      case SpeechWord(:final text, :final start):
        // Re-sync if the engine is on a later chunk than expected.
        if (text != _queue.first.text) {
          final i = _queue.toList().indexWhere((c) => c.text == text);
          if (i <= 0) return;
          for (var k = 0; k < i; k++) {
            _queue.removeFirst();
          }
        }
        final head = _queue.first;
        final sentence = head.sentenceAt(start);
        final next = !_headStarted || sentence > head.sentenceAt(_word);
        _headStarted = true;
        _word = start;
        _section = _sectionOf(head);
        state = state.copyWith(
          status: ReadingStatus.playing,
          position: _position(head, start),
        );
        if (_level != null && !_fading && next) _beginFade(sentence);
      case SpeechDone():
        if (!_headStarted) return;
        _queue.removeFirst();
        _headStarted = false;
        _doneAt = _clock.elapsedMilliseconds;
        _checkPace();
        // Already with the engine when "End of section" was chosen.
        if (_stopAtSectionEnd &&
            _queue.isNotEmpty &&
            _section != null &&
            _sectionOf(_queue.first) > _section!) {
          _sleepAt(_position(_queue.first, 0));
          return;
        }
        unawaited(_fill(_run));
      case SpeechCancelled():
        break;
      case SpeechFailed(:final network):
        final natural = _speaking;
        if (natural != null && natural.natural) {
          unawaited(_naturalStopped(natural));
          return;
        }
        _fail(network || _needsInternet());
    }
  }

  bool _needsInternet() {
    final v = ref.read(documentVoiceProvider).value?.voice;
    return v?.needsInternet ?? false;
  }

  /// The ST-01 position of [offset] in [chunk]'s text.
  Position _position(SpeechChunk chunk, int offset) {
    final part = chunk.partAt(offset);
    final len = part.end - part.start;
    final into = (offset - part.at).clamp(0, len);
    final map = _doc!.map;
    return Position(
      documentId: map.documentId,
      fingerprint: map.fingerprint,
      block: part.block,
      offset: part.start + into,
      page: part.page,
      section: part.section,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
  }

  /// Where to go on from: the start of the sentence being read.
  Position? _sentencePosition() {
    if (_queue.isEmpty) return state.position;
    final head = _queue.first;
    return _position(head, _headStarted ? head.sentenceAt(_word) : 0);
  }

  /// Stops the speech, keeping the place (spec 4.4).
  Future<void> pause() async {
    if (!ref.mounted || !state.active) return;
    final at = _sentencePosition();
    _halt();
    state = state.copyWith(status: ReadingStatus.paused, position: at);
    await ref.read(voiceEngineProvider).stop();
  }

  /// Ends reading, keeping the place: the next Play goes on from it, as
  /// after a restart (ST-17 plan 3.3).
  Future<void> stop() async {
    // Finished stays finished: Home says so, and Play starts again (Q5).
    if (!ref.mounted || state.status == ReadingStatus.finished) return;
    final was = state.active;
    final at = _sentencePosition();
    final scope = state.scope;
    _halt();
    _resolved = null;
    if (state.status != ReadingStatus.idle || state.position != at) {
      state = ReadingState(position: at, scope: at == null ? null : scope);
    }
    if (was) await ref.read(voiceEngineProvider).stop();
  }

  void _halt() {
    _run++;
    _busy = false;
    _speedTimer?.cancel();
    _queue.clear();
    _headStarted = false;
    _feed = null;
    _held = null;
    _endFade();
  }

  void _finish() {
    _halt();
    state = ReadingState(
      status: ReadingStatus.finished,
      position: state.position,
      scope: state.scope,
    );
  }

  /// The natural voice failed: the phone's voice goes on from the sentence
  /// (spec 7).
  Future<void> _naturalStopped(VoiceInfo voice) async {
    final at = _sentencePosition();
    ref.read(stoppedNaturalProvider.notifier).add(voice.id);
    if (at == null) return _fail(false);
    await startFrom(at);
    if (!ref.mounted) return;
    state = state.copyWith(notice: ReadingNotice.naturalStopped);
  }

  void _fail(bool network) {
    final at = _sentencePosition();
    _halt();
    state = state.copyWith(
      status: ReadingStatus.failed,
      position: at,
      network: network,
    );
    unawaited(ref.read(voiceEngineProvider).stop());
  }

  /// A new speed applies from the current sentence; a quick run of changes
  /// restarts once (spec 4.5, 5).
  void _speedChanged() {
    if (!state.active) return;
    _speedTimer?.cancel();
    _speedTimer = Timer(ref.read(speedPauseProvider), () async {
      if (!ref.mounted || !state.active) return;
      final at = _sentencePosition();
      if (at == null) return;
      await startFrom(at);
    });
  }
}
