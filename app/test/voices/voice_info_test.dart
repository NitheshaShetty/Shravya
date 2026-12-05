// Voice names, languages and quality (ST-12 task A2).
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/voices/voice_info.dart';

import 'fake_engine.dart';

void main() {
  test('languages in words', () {
    expect(languageWords('en-IN'), 'English (India)');
    expect(languageWords('en_US'), 'English (United States)');
    expect(languageWords('hi'), 'Hindi');
    expect(languageWords('hi-IN'), 'Hindi (India)');
    expect(languageWords('zh-Hant-TW'), 'Chinese (Taiwan)');
    expect(languageWords('ar-XA'), 'Arabic');
    expect(languageWords('es-419'), 'Spanish');
    expect(languageWords('qq-ZZ'), 'qq-ZZ');
    expect(languageOf('en-IN'), 'en');
    expect(regionOf('en-in'), 'IN');
    expect(regionOf('en'), isNull);
  });

  test('quality words', () {
    for (final w in ['very high', 'high', 'enhanced', 'premium']) {
      expect(qualityOf(w), VoiceQuality.high, reason: w);
    }
    for (final w in ['normal', 'low', 'very low', 'default']) {
      expect(qualityOf(w), VoiceQuality.standard, reason: w);
    }
    expect(qualityOf(null), isNull);
  });

  test('readable names and codes', () {
    for (final n in [
      'Aditi',
      'Samantha (Enhanced)',
      'Lekha',
      "O'Neil",
      'Mr. Bell',
    ]) {
      expect(isReadableName(n), isTrue, reason: n);
    }
    for (final n in [
      'en-in-x-ena-local',
      'SMTl01',
      'hi-IN-language',
      '',
      ' x',
    ]) {
      expect(isReadableName(n), isFalse, reason: n);
    }
  });

  test('codes are numbered per language, in a stable order', () {
    final a = voice('en-in-x-enb-local', 'en-IN');
    final b = voice('en-in-x-ena-local', 'en-IN');
    final c = voice('hi-in-x-hia-local', 'hi-IN');
    final d = voice('Aditi', 'en-IN', name: 'Aditi');
    final first = nameVoices([a, b, c, d]);
    expect(first.map((v) => (v.readableName, v.number, v.language)), [
      (null, 2, 'English (India)'),
      (null, 1, 'English (India)'),
      (null, 1, 'Hindi (India)'),
      ('Aditi', 0, 'English (India)'),
    ]);
    final again = nameVoices([d, c, b, a]);
    expect(again.firstWhere((v) => v.same(a)).number, 2);
    expect(again.firstWhere((v) => v.same(b)).number, 1);
  });

  test('two voices with one name in one language are numbered', () {
    final list = nameVoices([
      voice('com.apple.b', 'en-US', name: 'Alex'),
      voice('com.apple.a', 'en-US', name: 'Alex'),
      voice('com.apple.c', 'en-GB', name: 'Alex'),
    ]);
    expect(list.map((v) => v.number), [2, 1, 0]);
  });
}
