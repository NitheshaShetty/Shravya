// Saved voice choices (ST-12 plan 3.4): the default voice on the phone
// (shared_preferences, as the theme) and a document's own voice in
// `voice.json` in its import folder (as ST-11's `scope.json`).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../import/import_store.dart';
import 'voice_engine.dart';
import 'voice_info.dart';

/// A voice as it is saved: what finds it again, and the name the user saw,
/// for the "no longer on this phone" message (spec 4.6).
class SavedVoice {
  const SavedVoice({
    required this.id,
    required this.locale,
    required this.name,
  });

  factory SavedVoice.of(VoiceInfo voice, String name) =>
      SavedVoice(id: voice.id, locale: voice.locale, name: name);

  final String id;
  final String locale;
  final String name;

  /// To look the voice up in the current list (the other fields don't
  /// matter for that).
  RawVoice get key => RawVoice(id: id, engineName: id, locale: locale);

  Map<String, String> toJson() => {'id': id, 'locale': locale, 'name': name};

  /// Null for anything that isn't a saved voice.
  static SavedVoice? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'], locale = json['locale'], name = json['name'];
    if (id is! String || locale is! String || name is! String) return null;
    if (id.isEmpty || locale.isEmpty) return null;
    return SavedVoice(id: id, locale: locale, name: name);
  }

  /// Null when the voice is not in [voices] (it is missing).
  VoiceInfo? findIn(List<VoiceInfo> voices) {
    for (final v in voices) {
      if (v.same(key)) return v;
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is SavedVoice &&
      other.id == id &&
      other.locale == locale &&
      other.name == name;

  @override
  int get hashCode => Object.hash(id, locale, name);

  @override
  String toString() => 'SavedVoice($name, $id, $locale)';
}

/// Where the default voice is kept. [initial] is read before the first
/// frame.
abstract interface class DefaultVoiceStore {
  SavedVoice? get initial;
  Future<void> save(SavedVoice voice);
}

class PrefsDefaultVoiceStore implements DefaultVoiceStore {
  PrefsDefaultVoiceStore._(this._prefs);

  static const key = 'default_voice';

  final SharedPreferencesWithCache _prefs;

  /// Opens the store. If it can't be opened, the choice is kept for this
  /// session only.
  static Future<DefaultVoiceStore> open() async {
    try {
      final prefs = await SharedPreferencesWithCache.create(
        cacheOptions: const SharedPreferencesWithCacheOptions(allowList: {key}),
      );
      return PrefsDefaultVoiceStore._(prefs);
    } catch (_) {
      return MemoryDefaultVoiceStore();
    }
  }

  @override
  SavedVoice? get initial {
    try {
      final raw = _prefs.getString(key);
      return raw == null ? null : SavedVoice.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> save(SavedVoice voice) =>
      _prefs.setString(key, jsonEncode(voice.toJson()));
}

/// Keeps the default in memory only (tests, and the fallback).
class MemoryDefaultVoiceStore implements DefaultVoiceStore {
  MemoryDefaultVoiceStore([this.initial]);

  @override
  final SavedVoice? initial;

  SavedVoice? saved;

  @override
  Future<void> save(SavedVoice voice) async => saved = voice;
}

/// Overridden in main() with the opened store.
final defaultVoiceStoreProvider = Provider<DefaultVoiceStore>(
  (ref) => MemoryDefaultVoiceStore(),
);

extension VoiceFile on ImportFolder {
  File get voiceFile => File(p.join(dir.path, 'voice.json'));

  Future<void> writeVoice(SavedVoice voice) =>
      voiceFile.writeAsString(jsonEncode(voice.toJson()), flush: true);

  /// The document's own voice; null when none was chosen or the file is bad.
  Future<SavedVoice?> readVoice() async {
    try {
      return SavedVoice.fromJson(jsonDecode(await voiceFile.readAsString()));
    } on Object {
      return null;
    }
  }
}
