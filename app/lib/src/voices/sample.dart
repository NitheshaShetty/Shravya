// Hearing a voice (ST-12 spec 4.2, plan 3.7): one short sample at a time.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show AppLifecycleListener;
import 'package:shravya_contracts/shravya_contracts.dart';

import '../preview/preview_controller.dart';
import '../preview/preview_document.dart';
import '../reading/reading_controller.dart';
import 'voice_engine.dart';
import 'voice_info.dart';
import 'voice_state.dart';

enum SampleStatus { starting, speaking, failed, networkFailed }

class SampleState {
  const SampleState([this.id, this.locale, this.status]);

  /// The voice the state is about, or null when nothing is playing and
  /// nothing failed.
  final String? id;
  final String? locale;
  final SampleStatus? status;

  bool isAbout(VoiceInfo v) => v.id == id && v.locale == locale;

  /// The status for [v]'s row, or null.
  SampleStatus? of(VoiceInfo v) => isAbout(v) ? status : null;

  bool get playing =>
      status == SampleStatus.starting || status == SampleStatus.speaking;
}

/// The fixed sample sentences, from the string file.
class SampleTexts {
  const SampleTexts({required this.english, required this.hindi});
  final String english;
  final String hindi;
}

/// The sample sentence ("Hello. This is how your documents will sound.")
/// in more Indian languages (ST-12 Q2, changed 2026-12-12). English and
/// Hindi come from the string file.
const nativeSamples = {
  'bn': 'নমস্কার। আপনার নথিগুলি এভাবে শোনা যাবে।',
  'gu': 'નમસ્તે. તમારા દસ્તાવેજો આ રીતે સંભળાશે.',
  'kn': 'ನಮಸ್ಕಾರ. ನಿಮ್ಮ ದಾಖಲೆಗಳು ಹೀಗೆ ಕೇಳಿಸುತ್ತವೆ.',
  'ml': 'നമസ്കാരം. നിങ്ങളുടെ രേഖകൾ ഇങ്ങനെയാണ് കേൾക്കുക.',
  'mr': 'नमस्कार. तुमचे दस्तऐवज असे ऐकू येतील.',
  'or': 'ନମସ୍କାର। ଆପଣଙ୍କ ଦଲିଲଗୁଡ଼ିକ ଏମିତି ଶୁଣାଯିବ।',
  'pa': 'ਸਤ ਸ੍ਰੀ ਅਕਾਲ। ਤੁਹਾਡੇ ਦਸਤਾਵੇਜ਼ ਇਸ ਤਰ੍ਹਾਂ ਸੁਣਾਈ ਦੇਣਗੇ।',
  'ta': 'வணக்கம். உங்கள் ஆவணங்கள் இப்படித்தான் ஒலிக்கும்.',
  'te': 'నమస్కారం. మీ పత్రాలు ఇలా వినిపిస్తాయి.',
  'ur': 'السلام علیکم۔ آپ کی دستاویزات ایسی سنائی دیں گی۔',
};

/// Whether a voice's sample is a fixed sentence (no document needed).
bool hasFixedSample(String voiceLanguage) {
  final language = languageOf(voiceLanguage);
  return language == 'en' ||
      language == 'hi' ||
      nativeSamples.containsKey(language);
}

/// What a voice says (spec Q2): the fixed sentence in the voice's language
/// (English, Hindi and [nativeSamples]); for other languages the open
/// document's first sentence when it is in the voice's language; otherwise
/// the English sentence.
String sampleText(
  String voiceLanguage,
  SampleTexts texts, {
  String? documentLanguage,
  String? documentSentence,
}) {
  final language = languageOf(voiceLanguage);
  if (language == 'en') return texts.english;
  if (language == 'hi') return texts.hindi;
  if (nativeSamples[language] case final text?) return text;
  if (documentSentence != null &&
      documentLanguage != null &&
      languageOf(documentLanguage) == language) {
    return documentSentence;
  }
  return texts.english;
}

final _sentenceEnd = RegExp(r'[.!?।]["”’)]*(\s|$)');

/// The first sentence of the document's first spoken paragraph, cut at 200 characters
/// (at a word), from its first pages; null when there is none.
Future<String?> firstSentence(PreviewDocument doc) async {
  final source = PreviewChunkSource(doc);
  final last = doc.pageCount < 5 ? doc.pageCount : 5;
  for (var page = 1; page <= last; page++) {
    for (final b in await source.blocksForPage(page)) {
      if (b.role != BlockRole.body ||
          b.kind != BlockKind.paragraph ||
          b.text.trim().isEmpty) {
        continue; // Headings, lists and tables aren't sentences.
      }
      var text = b.text.trim().replaceAll(RegExp(r'\s+'), ' ');
      final end = _sentenceEnd.firstMatch(text);
      if (end != null) text = text.substring(0, end.end).trim();
      if (text.length > 200) {
        final cut = text.lastIndexOf(' ', 200);
        text = text.substring(0, cut > 0 ? cut : 200);
      }
      return text;
    }
  }
  return null;
}

/// How long a sample may take to start before it counts as failed.
/// Tests shorten it.
final sampleTimeoutProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 5),
);

final sampleProvider = NotifierProvider<SampleController, SampleState>(
  SampleController.new,
);

class SampleController extends Notifier<SampleState> {
  Timer? _timer;

  @override
  SampleState build() {
    final sub = ref.read(voiceEngineProvider).events.listen(_onEvent);
    // The sample stops when the app goes to the background (spec 4.2).
    final listener = AppLifecycleListener(onHide: stop);
    ref.onDispose(() {
      sub.cancel();
      listener.dispose();
      _timer?.cancel();
    });
    return const SampleState();
  }

  /// Plays [voice]'s sample; on the voice that is playing, stops it.
  Future<void> play(VoiceInfo voice, SampleTexts texts) async {
    if (state.isAbout(voice) && state.playing) return stop();
    // One speaker at a time: a sample pauses reading (ST-13 spec 4.4).
    await ref.read(readingProvider.notifier).pause();
    final engine = ref.read(voiceEngineProvider);
    _timer?.cancel();
    state = SampleState(voice.id, voice.locale, SampleStatus.starting);
    final doc = ref.read(previewDocumentProvider).value;
    final needsDocument = !hasFixedSample(voice.locale);
    final text = sampleText(
      voice.locale,
      texts,
      documentLanguage: doc?.map.language,
      documentSentence: needsDocument && doc != null
          ? await _sentence(doc)
          : null,
    );
    if (!state.isAbout(voice) || state.status != SampleStatus.starting) return;
    _timer = Timer(ref.read(sampleTimeoutProvider), () {
      if (state.isAbout(voice) && state.status == SampleStatus.starting) {
        _fail(voice.needsInternet);
        unawaited(engine.stop());
      }
    });
    try {
      await engine.speak(voice.raw, text);
    } on Object {
      if (state.isAbout(voice)) _fail(voice.needsInternet);
    }
  }

  Future<String?> _sentence(PreviewDocument doc) async {
    try {
      return await firstSentence(doc);
    } on Object {
      return null; // A broken chunk: the English sentence instead.
    }
  }

  /// Stops the sample, if one is playing.
  Future<void> stop() async {
    _timer?.cancel();
    if (!ref.mounted) return; // The app is closing.
    final wasPlaying = state.playing;
    if (state.id != null) state = const SampleState();
    if (wasPlaying) await ref.read(voiceEngineProvider).stop();
  }

  void _fail(bool network) {
    _timer?.cancel();
    state = SampleState(
      state.id,
      state.locale,
      network ? SampleStatus.networkFailed : SampleStatus.failed,
    );
  }

  void _onEvent(SampleEvent event) {
    if (!state.playing) return;
    switch (event) {
      case SampleStarted():
        _timer?.cancel();
        state = SampleState(state.id, state.locale, SampleStatus.speaking);
      case SampleDone():
        // Starting a sample stops the one before, and the engine reports
        // that as done: only a speaking sample can end.
        if (state.status == SampleStatus.speaking) {
          state = const SampleState();
        }
      case SampleFailed(:final network):
        final voice = _current();
        _fail(network || (voice?.needsInternet ?? false));
    }
  }

  VoiceInfo? _current() {
    final list = ref.read(voicesProvider).value?.voices ?? const [];
    for (final v in list) {
      if (v.id == state.id && v.locale == state.locale) return v;
    }
    return null;
  }
}
