// Voices as the screens show them (ST-12 plan 3.2): a readable name or a
// number, the language in words, and the quality.
import '../../l10n/language_names_en.dart';
import 'voice_engine.dart';

/// The first part of a BCP 47 tag, lower case: `en-IN` gives `en`.
String languageOf(String tag) => tag.split(RegExp('[-_]')).first.toLowerCase();

/// The region of a tag, upper case, or null: `en-IN` gives `IN`;
/// `zh-Hant-TW` gives `TW`.
String? regionOf(String tag) {
  for (final part in tag.split(RegExp('[-_]')).skip(1)) {
    if (RegExp(r'^[A-Za-z]{2}$').hasMatch(part)) return part.toUpperCase();
  }
  return null;
}

/// A tag in words: "English (India)", "Hindi", or the tag itself when the
/// language isn't in the table.
String languageWords(String tag) {
  final language = languageNames[languageOf(tag)];
  if (language == null) return tag;
  final region = regionNames[regionOf(tag)];
  return region == null ? language : '$language ($region)';
}

enum VoiceQuality { high, standard }

/// Android "very high" and "high", iOS "enhanced" and "premium" are high;
/// other words are standard; no word, no label.
VoiceQuality? qualityOf(String? word) => switch (word) {
  null => null,
  'very high' || 'high' || 'enhanced' || 'premium' => VoiceQuality.high,
  _ => VoiceQuality.standard,
};

final _readable = RegExp(r"^\p{L}[\p{L} .'()]*$", unicode: true);

/// A name people can read ("Aditi", "Samantha (Enhanced)"), not a code
/// such as `en-in-x-ena-local`.
bool isReadableName(String name) => _readable.hasMatch(name);

class VoiceInfo {
  const VoiceInfo({
    required this.raw,
    required this.language,
    this.readableName,
    this.number = 0,
    this.installed = true,
  });

  final RawVoice raw;

  /// The language in words, "English (India)".
  final String language;

  /// The engine's name when people can read it; null for a code.
  final String? readableName;

  /// For a code: its number in its language ("English (India) voice 2").
  /// For a readable name shared by two voices of one language: which one.
  /// Otherwise 0.
  final int number;

  /// False for a natural voice whose pack isn't on the phone yet (ST-29):
  /// shown, but not chosen or heard until the pack is downloaded.
  final bool installed;

  /// The same voice, its pack not on the phone.
  VoiceInfo toGet() => VoiceInfo(
    raw: raw,
    language: language,
    readableName: readableName,
    number: number,
    installed: false,
  );

  String get id => raw.id;
  String get locale => raw.locale;
  String get languageCode => languageOf(raw.locale);
  VoiceQuality? get quality => qualityOf(raw.quality);
  bool get needsInternet => raw.needsInternet;

  /// Made by Shravya (ST-29), not the phone's engine.
  bool get natural => raw.natural != null;

  bool same(RawVoice other) => raw.id == other.id && raw.locale == other.locale;

  @override
  String toString() => 'VoiceInfo(${readableName ?? '#$number'}, $language)';
}

/// Names a voice list (plan 3.2). In each language, codes are numbered in
/// the sorted order of their ids, so a voice keeps its number however the
/// engine orders the list. Readable names shared within one language are
/// numbered the same way. The list keeps the engine's order.
List<VoiceInfo> nameVoices(List<RawVoice> voices) {
  final byLanguage = <String, List<RawVoice>>{};
  for (final v in voices) {
    byLanguage.putIfAbsent(languageWords(v.locale), () => []).add(v);
  }
  final numbers = <RawVoice, int>{};
  for (final group in byLanguage.values) {
    final codes = group.where((v) => !isReadableName(v.engineName)).toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    for (var i = 0; i < codes.length; i++) {
      numbers[codes[i]] = i + 1;
    }
    final byName = <String, List<RawVoice>>{};
    for (final v in group.where((v) => isReadableName(v.engineName))) {
      byName.putIfAbsent(v.engineName, () => []).add(v);
    }
    for (final same in byName.values.where((s) => s.length > 1)) {
      same.sort((a, b) => a.id.compareTo(b.id));
      for (var i = 0; i < same.length; i++) {
        numbers[same[i]] = i + 1;
      }
    }
  }
  return [
    for (final v in voices)
      VoiceInfo(
        raw: v,
        language: languageWords(v.locale),
        readableName: isReadableName(v.engineName) ? v.engineName : null,
        number: numbers[v] ?? 0,
      ),
  ];
}
