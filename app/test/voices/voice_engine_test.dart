// Reading flutter_tts's voice lists (ST-12 task A1).
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/voices/voice_engine.dart';

Map<String, String> android(
  String name,
  String locale, {
  String quality = 'normal',
  bool network = false,
  String features = '',
}) => {
  'name': name,
  'locale': locale,
  'quality': quality,
  'latency': 'normal',
  'network_required': network ? '1' : '0',
  'features': features,
};

void main() {
  test('an Android voice', () {
    final v = rawVoicesFrom([
      android('en-in-x-ena-local', 'en-IN', quality: 'very high'),
    ]).single;
    expect(v.id, 'en-in-x-ena-local');
    expect(v.engineName, 'en-in-x-ena-local');
    expect(v.locale, 'en-IN');
    expect(v.quality, 'very high');
    expect(v.needsInternet, isFalse);
    expect(v.selector, {
      'name': 'en-in-x-ena-local',
      'locale': 'en-IN',
      'identifier': 'en-in-x-ena-local',
    });
  });

  test('an iOS voice: the identifier is the id', () {
    final v = rawVoicesFrom([
      {
        'name': 'Lekha',
        'locale': 'hi-IN',
        'quality': 'enhanced',
        'gender': 'female',
        'identifier': 'com.apple.voice.enhanced.hi-IN.Lekha',
      },
    ]).single;
    expect(v.id, 'com.apple.voice.enhanced.hi-IN.Lekha');
    expect(v.engineName, 'Lekha');
    expect(v.quality, 'enhanced');
    expect(v.selector['identifier'], v.id);
  });

  test('voices not downloaded are left out', () {
    final list = rawVoicesFrom([
      android('hi-in-x-hia-local', 'hi-IN', features: 'notInstalled'),
      android('hi-in-x-hic-local', 'hi-IN'),
    ]);
    expect(list.map((v) => v.id), ['hi-in-x-hic-local']);
  });

  test('the network twin of a local voice is left out', () {
    final list = rawVoicesFrom([
      android('en-in-x-ena-network', 'en-IN', network: true),
      android('en-in-x-ena-local', 'en-IN'),
      android('en-in-x-enb-network', 'en-IN', network: true),
    ]);
    expect(list.map((v) => v.id), ['en-in-x-ena-local', 'en-in-x-enb-network']);
    expect(list.last.needsInternet, isTrue);
  });

  test('language stand-ins only when no real voice speaks the language', () {
    final list = rawVoicesFrom([
      android('en-IN-language', 'en-IN', features: 'legacySetLanguageVoice'),
      android('en-in-x-ena-local', 'en-IN'),
      android('ta-IN-language', 'ta-IN', features: 'legacySetLanguageVoice'),
    ]);
    expect(list.map((v) => v.id), ['en-in-x-ena-local', 'ta-IN-language']);
  });

  test('broken entries, duplicates and unknown quality', () {
    final list = rawVoicesFrom([
      'not a map',
      {'name': '', 'locale': 'en-US'},
      {'name': 'x'},
      android('a', 'en_US', quality: 'unknown'),
      android('a', 'en_US'),
    ]);
    expect(list.single.locale, 'en-US');
    expect(list.single.quality, isNull);
  });

  test('network errors', () {
    expect(isNetworkError('Error from TextToSpeech (speak) - -6'), isTrue);
    expect(isNetworkError('Error from TextToSpeech (speak) - -7'), isTrue);
    expect(isNetworkError('Error from TextToSpeech (speak) - -5'), isFalse);
    expect(isNetworkError('Error from TextToSpeech (speak)'), isFalse);
    expect(isNetworkError(null), isFalse);
  });
}
