// The phone's speech engine, as the app sees it (ST-12 plan 3.1): the
// installed voices, the phone's default voice, and a short sample. Since
// ST-13 (plan 3.3) it also reads a document: chunks queued one after
// another, with start, word and done events. The real engine wraps
// `flutter_tts`; tests use a fake.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../natural/catalog.dart';

/// One voice as the engine gives it, before naming (plan 3.2).
class RawVoice {
  const RawVoice({
    required this.id,
    required this.engineName,
    required this.locale,
    this.quality,
    this.needsInternet = false,
    this.natural,
  });

  /// What identifies the voice: Android's voice name, iOS's identifier.
  final String id;

  /// The engine's own name ("Aditi", or a code such as `en-in-x-ena-local`).
  final String engineName;

  /// A BCP 47 tag, such as `en-IN`.
  final String locale;

  /// The engine's quality word, lower case ("very high", "enhanced"), or
  /// null when the engine doesn't say.
  final String? quality;

  final bool needsInternet;

  /// A natural voice (ST-29), made by Shravya; null for the phone's.
  final NaturalVoice? natural;

  /// What `flutter_tts` needs to select the voice. Android matches `name`
  /// and `locale`; iOS uses `identifier` first.
  Map<String, String> get selector => {
    'name': engineName,
    'locale': locale,
    'identifier': id,
  };

  @override
  String toString() => 'RawVoice($id, $locale)';
}

/// What happened to a sample.
sealed class SampleEvent {
  const SampleEvent();
}

final class SampleStarted extends SampleEvent {
  const SampleStarted();
}

/// It ended, or was stopped.
final class SampleDone extends SampleEvent {
  const SampleDone();
}

final class SampleFailed extends SampleEvent {
  const SampleFailed({this.network = false});

  /// The engine said the voice needs the internet and couldn't reach it.
  final bool network;
}

/// What happened while reading (ST-13 plan 3.3). Android's start and done
/// events carry no request id: they come in the order requests were queued.
sealed class SpeechEvent {
  const SpeechEvent();
}

/// The next queued request started.
final class SpeechStarted extends SpeechEvent {
  const SpeechStarted();
}

/// A word of the request being spoken: [start] to [end] in [text].
final class SpeechWord extends SpeechEvent {
  const SpeechWord(this.text, this.start, this.end);
  final String text;
  final int start;
  final int end;
}

/// The request being spoken ended.
final class SpeechDone extends SpeechEvent {
  const SpeechDone();
}

/// Speech was stopped.
final class SpeechCancelled extends SpeechEvent {
  const SpeechCancelled();
}

final class SpeechFailed extends SpeechEvent {
  const SpeechFailed({this.network = false});
  final bool network;
}

abstract class VoiceEngine {
  /// The installed voices (plan 3.1: not-downloaded voices and the network
  /// twin of a local voice are left out).
  Future<List<RawVoice>> voices();

  /// The phone's own default voice, or null when the engine doesn't say.
  Future<RawVoice?> phoneDefault();

  /// The package name of the phone's default speech engine
  /// ("com.google.android.tts"), or null when it can't be told (iOS, or
  /// the engine doesn't say). ST-26 opens its voice download screen.
  Future<String?> defaultEngine();

  /// Stops any speech, then speaks [text] with [voice] at [rate] (an
  /// engine rate, see `engineRate`; null keeps the last one).
  Future<void> speak(RawVoice voice, String text, {double? rate});

  Future<void> stop();

  Stream<SampleEvent> get events;

  /// Stops any speech and gets ready to read with [voice] at [rate]: later
  /// [enqueue] calls queue up instead of replacing each other.
  Future<void> prepare(RawVoice voice, double rate);

  /// Queues [text] after the requests already queued, at [volume] (0 to 1,
  /// of the phone's own volume; ST-19's fade).
  Future<void> enqueue(String text, {double volume = 1});

  Stream<SpeechEvent> get speech;
}

/// Turns one `flutter_tts` voice map into a [RawVoice], or null when it
/// lacks a name or a locale.
RawVoice? rawVoiceFrom(Map<Object?, Object?> map) {
  final name = map['name']?.toString() ?? '';
  final locale = (map['locale']?.toString() ?? '').replaceAll('_', '-');
  if (name.isEmpty || locale.isEmpty) return null;
  final identifier = map['identifier']?.toString() ?? '';
  final quality = map['quality']?.toString().toLowerCase();
  return RawVoice(
    id: identifier.isNotEmpty ? identifier : name,
    engineName: name,
    locale: locale,
    quality: quality == null || quality.isEmpty || quality == 'unknown'
        ? null
        : quality,
    needsInternet: map['network_required']?.toString() == '1',
  );
}

Set<String> _features(Map<Object?, Object?> map) =>
    (map['features']?.toString() ?? '')
        .split('\t')
        .where((f) => f.isNotEmpty)
        .toSet();

/// The installed voices from `flutter_tts`'s voice list (Android and iOS
/// shapes), as plan 3.1 says:
/// - Android voices marked `notInstalled` are left out;
/// - a `-network` voice is left out when its `-local` twin is there;
/// - Android's per-language stand-ins (`legacySetLanguageVoice`) are left
///   out when a real voice speaks that language.
List<RawVoice> rawVoicesFrom(List<Object?> list) {
  final kept = <(RawVoice, Set<String>)>[];
  final seen = <String>{};
  for (final item in list) {
    if (item is! Map) continue;
    final features = _features(item);
    if (features.contains('notInstalled')) continue;
    final voice = rawVoiceFrom(item);
    if (voice == null || !seen.add('${voice.id}|${voice.locale}')) continue;
    kept.add((voice, features));
  }
  final names = {for (final (v, _) in kept) v.engineName};
  final realLocales = {
    for (final (v, f) in kept)
      if (!f.contains('legacySetLanguageVoice')) v.locale.toLowerCase(),
  };
  return [
    for (final (v, f) in kept)
      if (!(v.engineName.endsWith('-network') &&
              names.contains(
                '${v.engineName.substring(0, v.engineName.length - 8)}-local',
              )) &&
          !(f.contains('legacySetLanguageVoice') &&
              realLocales.contains(v.locale.toLowerCase())))
        v,
  ];
}

/// Android reports errors as "Error from TextToSpeech (speak) - <code>";
/// -6 and -7 are network errors.
bool isNetworkError(Object? message) {
  final m = RegExp(r'-\s*(-?\d+)\s*$').firstMatch('${message ?? ''}');
  final code = m == null ? null : int.tryParse(m.group(1)!);
  return code == -6 || code == -7;
}

/// The real engine.
class FlutterTtsEngine implements VoiceEngine {
  FlutterTtsEngine([FlutterTts? tts, TargetPlatform? platform])
    : _tts = tts ?? FlutterTts(),
      _android = (platform ?? defaultTargetPlatform) == TargetPlatform.android {
    if ((platform ?? defaultTargetPlatform) == TargetPlatform.iOS) {
      // Speech uses the app's audio session, set for spoken audio, so it
      // goes on in the background and calls interrupt it (ST-15 plan 3.6).
      unawaited(_iosSession());
    }
    _tts.setStartHandler(() {
      _events.add(const SampleStarted());
      _speech.add(const SpeechStarted());
    });
    _tts.setCompletionHandler(() {
      _events.add(const SampleDone());
      _speech.add(const SpeechDone());
    });
    _tts.setCancelHandler(() {
      _events.add(const SampleDone());
      _speech.add(const SpeechCancelled());
    });
    _tts.setProgressHandler(
      (text, start, end, _) => _speech.add(SpeechWord(text, start, end)),
    );
    _tts.setErrorHandler((message) {
      final network = isNetworkError(message);
      _events.add(SampleFailed(network: network));
      _speech.add(SpeechFailed(network: network));
    });
  }

  final FlutterTts _tts;
  final bool _android;

  Future<void> _iosSession() async {
    try {
      await _tts.setSharedInstance(true);
      await _tts.setIosAudioCategory(
        IosTextToSpeechAudioCategory.playback,
        const [],
        IosTextToSpeechAudioMode.spokenAudio,
      );
    } on Object {
      // The engine's own default still speaks.
    }
  }

  /// The last volume given to the engine. It is kept between requests.
  double _volume = 1;

  Future<void> _setVolume(double volume) async {
    if (volume == _volume) return;
    _volume = volume;
    await _tts.setVolume(volume);
  }

  final _events = StreamController<SampleEvent>.broadcast();
  final _speech = StreamController<SpeechEvent>.broadcast();

  // Android's queue mode: 0 replaces what is speaking, 1 queues after it.
  // iOS always queues; `stop` clears its queue.
  Future<void> _queueMode(int mode) async {
    if (_android) await _tts.setQueueMode(mode);
  }

  @override
  Stream<SampleEvent> get events => _events.stream;

  @override
  Stream<SpeechEvent> get speech => _speech.stream;

  @override
  Future<List<RawVoice>> voices() async {
    final list = await _tts.getVoices;
    return list is List ? rawVoicesFrom(list) : const [];
  }

  @override
  Future<RawVoice?> phoneDefault() async {
    try {
      final map = await _tts.getDefaultVoice;
      return map is Map && map.isNotEmpty ? rawVoiceFrom(map) : null;
    } on Object {
      return null; // iOS has no such call.
    }
  }

  @override
  Future<String?> defaultEngine() async {
    if (!_android) return null;
    try {
      final name = await _tts.getDefaultEngine;
      return name is String && name.isNotEmpty ? name : null;
    } on Object {
      return null;
    }
  }

  @override
  Future<void> speak(RawVoice voice, String text, {double? rate}) async {
    await _tts.stop();
    await _queueMode(0);
    await _tts.setVoice(voice.selector);
    if (rate != null) await _tts.setSpeechRate(rate);
    await _setVolume(1);
    await _tts.speak(text);
  }

  @override
  Future<void> prepare(RawVoice voice, double rate) async {
    await _tts.stop();
    await _queueMode(1);
    await _tts.setVoice(voice.selector);
    await _tts.setSpeechRate(rate);
  }

  @override
  Future<void> enqueue(String text, {double volume = 1}) async {
    await _setVolume(volume);
    await _tts.speak(text);
  }

  @override
  Future<void> stop() async {
    await _tts.stop();
  }
}
