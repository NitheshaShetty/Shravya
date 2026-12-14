// The automatic voice choice (ST-12 spec 4.5, plan 3.3).
import 'voice_engine.dart';
import 'voice_info.dart';

enum ChoiceReason {
  /// The default voice speaks the document's language.
  defaultVoice,

  /// The best voice in the document's language.
  language,

  /// The document's language is unknown: the default or the phone's voice.
  fallback,

  /// No voice speaks the document's language: the default or the phone's
  /// voice, and the screen says so.
  noLanguageVoice,

  /// No voices at all.
  none,
}

class VoiceChoice {
  const VoiceChoice(this.voice, this.reason);
  final VoiceInfo? voice;
  final ChoiceReason reason;

  @override
  String toString() => 'VoiceChoice($voice, ${reason.name})';
}

VoiceInfo? _find(List<VoiceInfo> voices, RawVoice? wanted) {
  if (wanted == null) return null;
  for (final v in voices) {
    if (v.same(wanted)) return v;
  }
  return null;
}

/// Picks a voice for a document as spec 4.5 says:
/// 1. the default voice, if it speaks the document's language;
/// 2. else the best voice in that language: the phone's region first, then
///    voices that work offline, then high quality, then the phone's own
///    default voice, then by id (so the choice is stable); a natural voice
///    (ST-29) only when no phone voice speaks the language;
/// 3. else (language unknown, or no voice for it) the default voice, the
///    phone's default voice, or the best voice in the phone's language.
VoiceChoice chooseVoice({
  required List<VoiceInfo> voices,
  required String documentLanguage,
  RawVoice? defaultVoice,
  RawVoice? phoneDefault,
  String? phoneLocale,
}) {
  if (voices.isEmpty) return const VoiceChoice(null, ChoiceReason.none);
  final known = documentLanguage != 'unknown' && documentLanguage.isNotEmpty;
  final language = languageOf(documentLanguage);
  final saved = _find(voices, defaultVoice);
  if (known && saved != null && saved.languageCode == language) {
    return VoiceChoice(saved, ChoiceReason.defaultVoice);
  }
  final phone = _find(voices, phoneDefault);
  final region = phoneLocale == null ? null : regionOf(phoneLocale);

  VoiceInfo best(Iterable<VoiceInfo> from) {
    int score(VoiceInfo v) =>
        (region != null && regionOf(v.locale) == region ? 8 : 0) +
        (v.needsInternet ? 0 : 4) +
        (v.quality == VoiceQuality.high ? 2 : 0) +
        (phone != null && v.same(phone.raw) ? 1 : 0);
    final list = from.toList()
      ..sort((a, b) {
        final byScore = score(b).compareTo(score(a));
        return byScore != 0 ? byScore : a.id.compareTo(b.id);
      });
    return list.first;
  }

  /// Phone voices, unless there are none: natural voices stay the
  /// person's own choice (ST-29 spec 4.1).
  Iterable<VoiceInfo> phoneFirst(Iterable<VoiceInfo> from) {
    final own = from.where((v) => !v.natural);
    return own.isNotEmpty ? own : from;
  }

  if (known) {
    final speaking = voices.where((v) => v.languageCode == language);
    if (speaking.isNotEmpty) {
      return VoiceChoice(best(phoneFirst(speaking)), ChoiceReason.language);
    }
  }
  final reason = known ? ChoiceReason.noLanguageVoice : ChoiceReason.fallback;
  if (saved != null) return VoiceChoice(saved, reason);
  if (phone != null) return VoiceChoice(phone, reason);
  final phoneLanguage = phoneLocale == null ? null : languageOf(phoneLocale);
  final pool = phoneFirst(voices);
  final local = pool.where((v) => v.languageCode == phoneLanguage);
  return VoiceChoice(best(local.isNotEmpty ? local : pool), reason);
}
