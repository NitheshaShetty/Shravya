// Saved voice choices (ST-12 task A4).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/voices/saved_voice.dart';
import 'package:shravya/src/voices/voice_info.dart';

import 'fake_engine.dart';

const aditi = SavedVoice(
  id: 'en-in-x-ena-local',
  locale: 'en-IN',
  name: 'Aditi',
);
const priya = SavedVoice(
  id: 'hi-in-x-hia-local',
  locale: 'hi-IN',
  name: 'Priya',
);

void main() {
  group('the default voice on the phone', () {
    void useStorage(Map<String, Object> data) {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData(data);
    }

    test('nothing saved', () async {
      useStorage({});
      final store = await PrefsDefaultVoiceStore.open();
      expect(store, isA<PrefsDefaultVoiceStore>());
      expect(store.initial, isNull);
    });

    test('a saved voice is there after a restart', () async {
      useStorage({});
      await (await PrefsDefaultVoiceStore.open()).save(aditi);
      expect((await PrefsDefaultVoiceStore.open()).initial, aditi);
      final raw = await SharedPreferencesAsync().getString(
        PrefsDefaultVoiceStore.key,
      );
      expect(raw, contains('en-in-x-ena-local'));
    });

    test('a broken value reads as nothing saved', () async {
      for (final bad in <Object>['banana', '{"id": 3}', '[]', 42]) {
        useStorage({PrefsDefaultVoiceStore.key: bad});
        expect((await PrefsDefaultVoiceStore.open()).initial, isNull);
      }
    });
  });

  group('a document voice in the import folder', () {
    late Directory tmp;
    late ImportFolder folder;
    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('voice_file_');
      folder = ImportFolder(tmp);
    });
    tearDown(() => tmp.delete(recursive: true));

    test('written and read back; a second choice replaces the first', () async {
      expect(await folder.readVoice(), isNull);
      await folder.writeVoice(aditi);
      expect(await folder.readVoice(), aditi);
      await folder.writeVoice(priya);
      expect(await folder.readVoice(), priya);
    });

    test('a document voice does not touch the default', () async {
      final store = MemoryDefaultVoiceStore(aditi);
      await folder.writeVoice(priya);
      expect(store.saved, isNull);
      expect(store.initial, aditi);
    });

    test('a broken file reads as no choice', () async {
      for (final bad in [
        '',
        'not json',
        '{"id": "x"}',
        '{"id": 1, "locale": "en", "name": "x"}',
      ]) {
        await folder.voiceFile.writeAsString(bad);
        expect(await folder.readVoice(), isNull, reason: bad);
      }
    });
  });

  test('finding a saved voice; a missing one keeps its entry', () {
    final voices = nameVoices([
      voice('en-in-x-ena-local', 'en-IN'),
      voice('hi-in-x-hia-local', 'hi-IN'),
    ]);
    expect(aditi.findIn(voices)?.id, 'en-in-x-ena-local');
    // Same id, other locale: not the same voice.
    const other = SavedVoice(
      id: 'en-in-x-ena-local',
      locale: 'en-US',
      name: 'x',
    );
    expect(other.findIn(voices), isNull);
    const gone = SavedVoice(
      id: 'en-us-x-sfg-local',
      locale: 'en-US',
      name: 'Sam',
    );
    expect(gone.findIn(voices), isNull);
    expect(gone.name, 'Sam');
  });
}
