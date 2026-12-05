// The automatic voice choice (ST-12 task A3, spec 4.5).
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/voices/choose_voice.dart';
import 'package:shravya/src/voices/voice_info.dart';

import 'fake_engine.dart';

final enUs = voice('en-us-x-sfg-local', 'en-US', quality: 'high');
final enIn = voice('en-in-x-ena-local', 'en-IN', quality: 'normal');
final enInNet = voice(
  'en-in-x-enc-network',
  'en-IN',
  quality: 'very high',
  needsInternet: true,
);
final enInHigh = voice('en-in-x-end-local', 'en-IN', quality: 'very high');
final hiIn = voice('hi-in-x-hia-local', 'hi-IN', quality: 'high');
final hiInNet = voice('hi-in-x-hic-network', 'hi-IN', needsInternet: true);

VoiceChoice choose(
  List<dynamic> raws,
  String language, {
  dynamic defaultVoice,
  dynamic phoneDefault,
  String? phoneLocale = 'en-IN',
}) => chooseVoice(
  voices: nameVoices(raws.cast()),
  documentLanguage: language,
  defaultVoice: defaultVoice,
  phoneDefault: phoneDefault,
  phoneLocale: phoneLocale,
);

String? id(VoiceChoice c) => c.voice?.id;

void main() {
  test('1. the default voice when it speaks the language, any region', () {
    final c = choose([enUs, enIn, hiIn], 'en', defaultVoice: enUs);
    expect((id(c), c.reason), (enUs.id, ChoiceReason.defaultVoice));
  });

  test('a default voice in another language is not used for the document', () {
    final c = choose([enIn, hiIn], 'hi', defaultVoice: enIn);
    expect((id(c), c.reason), (hiIn.id, ChoiceReason.language));
  });

  test('a default voice that is no longer installed is not used', () {
    final c = choose([enIn], 'en', defaultVoice: enUs);
    expect((id(c), c.reason), (enIn.id, ChoiceReason.language));
  });

  test('2. the phone region comes first', () {
    expect(id(choose([enUs, enIn], 'en')), enIn.id);
    expect(id(choose([enUs, enIn], 'en', phoneLocale: 'en-US')), enUs.id);
  });

  test('then offline, then quality, then the phone default, then id', () {
    // Offline beats a better voice that needs the internet.
    expect(id(choose([enInNet, enIn], 'en')), enIn.id);
    // Quality among offline voices of the region.
    expect(id(choose([enIn, enInHigh], 'en')), enInHigh.id);
    // The phone's default breaks a tie.
    final twin = voice('en-in-x-enb-local', 'en-IN', quality: 'normal');
    expect(id(choose([enIn, twin], 'en', phoneDefault: twin)), twin.id);
    // Otherwise the id.
    expect(id(choose([twin, enIn], 'en')), enIn.id);
  });

  test('a document tag with a region matches by language', () {
    expect(id(choose([enUs, hiIn], 'en-GB')), enUs.id);
  });

  test('Hindi documents get a Hindi voice, offline first', () {
    final c = choose([enIn, hiInNet, hiIn], 'hi');
    expect((id(c), c.reason), (hiIn.id, ChoiceReason.language));
  });

  test('only a voice that needs the internet: it is used', () {
    expect(id(choose([enIn, hiInNet], 'hi')), hiInNet.id);
  });

  test(
    '3. unknown language: the default, the phone default, the phone language',
    () {
      expect(
        (
          id(choose([enIn, hiIn], 'unknown', defaultVoice: hiIn)),
          choose([enIn, hiIn], 'unknown').reason,
        ),
        (hiIn.id, ChoiceReason.fallback),
      );
      expect(id(choose([enIn, hiIn], 'unknown', phoneDefault: hiIn)), hiIn.id);
      expect(
        id(choose([enUs, enIn, hiIn], 'unknown', phoneLocale: 'hi-IN')),
        hiIn.id,
      );
      expect(
        id(choose([enUs, hiIn], 'unknown', phoneLocale: 'ta-IN')),
        isNotNull,
      );
    },
  );

  test(
    'no voice for the language: the default or the phone voice, and why',
    () {
      final c = choose([enIn, enUs], 'ta', defaultVoice: enUs);
      expect((id(c), c.reason), (enUs.id, ChoiceReason.noLanguageVoice));
      final d = choose([enUs, enIn], 'ta');
      expect((id(d), d.reason), (enIn.id, ChoiceReason.noLanguageVoice));
    },
  );

  test('nothing installed', () {
    final c = choose([], 'en');
    expect((c.voice, c.reason), (null, ChoiceReason.none));
  });
}
