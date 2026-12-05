// The real voice list from the OnePlus Nord (ST-12 task F2, 2026-12-05):
// 473 engine voices, of which 18 are kept. The choices match what the
// phone test saw.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/voices/choose_voice.dart';
import 'package:shravya/src/voices/voice_engine.dart';
import 'package:shravya/src/voices/voice_info.dart';

void main() {
  final list = jsonDecode(
    File('test/voices/fixtures/nord_voices.json').readAsStringSync(),
  ) as List<Object?>;
  final raws = rawVoicesFrom(list);
  final voices = nameVoices(raws);
  final phoneDefault = rawVoiceFrom(
    list.cast<Map<Object?, Object?>>().firstWhere(
      (v) => v['name'] == 'en-US-language',
    ),
  );

  VoiceChoice choose(String language) => chooseVoice(
    voices: voices,
    documentLanguage: language,
    phoneDefault: phoneDefault,
    phoneLocale: 'en-US',
  );

  test('473 engine voices: 18 installed, offline, in 4 languages', () {
    expect(list, hasLength(473));
    expect(raws, hasLength(18));
    expect(raws.where((v) => v.needsInternet), isEmpty);
    expect(raws.map((v) => v.locale).toSet(), {
      'en-US',
      'en-IN',
      'hi-IN',
      'ta-IN',
    });
  });

  test('all are code names, numbered per language', () {
    expect(voices.where((v) => v.readableName != null), isEmpty);
    final enUs = voices.where((v) => v.locale == 'en-US').toList();
    expect(enUs, hasLength(8));
    expect(enUs.map((v) => v.number).toSet(), {1, 2, 3, 4, 5, 6, 7, 8});
  });

  test('the choices the phone made', () {
    final en = choose('en');
    expect(
      (en.voice?.id, en.reason),
      ('en-us-x-iob-local', ChoiceReason.language),
    );
    final hi = choose('hi');
    expect(
      (hi.voice?.id, hi.reason),
      ('hi-in-x-hia-local', ChoiceReason.language),
    );
    final ta = choose('ta');
    expect(ta.voice?.locale, 'ta-IN');
  });
}
