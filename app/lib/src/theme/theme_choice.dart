// The theme choice: Light, Dark or System (spec 4.4, plan 4.3).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ThemeChoice {
  light,
  dark,
  system;

  ThemeMode get mode => switch (this) {
    ThemeChoice.light => ThemeMode.light,
    ThemeChoice.dark => ThemeMode.dark,
    ThemeChoice.system => ThemeMode.system,
  };

  /// The stored value back to a choice. Anything unknown gives [system].
  static ThemeChoice parse(String? stored) => ThemeChoice.values.firstWhere(
    (c) => c.name == stored,
    orElse: () => ThemeChoice.system,
  );
}

/// Where the choice is kept. [initial] is read before the first frame.
abstract interface class ThemeChoiceStore {
  ThemeChoice get initial;
  Future<void> save(ThemeChoice choice);
}

/// Keeps the choice on the phone with shared_preferences.
class PrefsThemeChoiceStore implements ThemeChoiceStore {
  PrefsThemeChoiceStore._(this._prefs);

  static const key = 'theme_choice';

  final SharedPreferencesWithCache _prefs;

  /// Opens the store. If it can't be opened, the app still starts, with
  /// System, and the choice is kept for this session only.
  static Future<ThemeChoiceStore> open() async {
    try {
      final prefs = await SharedPreferencesWithCache.create(
        cacheOptions: const SharedPreferencesWithCacheOptions(allowList: {key}),
      );
      return PrefsThemeChoiceStore._(prefs);
    } catch (_) {
      return MemoryThemeChoiceStore();
    }
  }

  @override
  ThemeChoice get initial {
    try {
      return ThemeChoice.parse(_prefs.getString(key));
    } catch (_) {
      return ThemeChoice.system;
    }
  }

  @override
  Future<void> save(ThemeChoice choice) => _prefs.setString(key, choice.name);
}

/// A store that keeps the choice in memory only (tests, and the fallback).
class MemoryThemeChoiceStore implements ThemeChoiceStore {
  MemoryThemeChoiceStore([this.initial = ThemeChoice.system]);

  @override
  final ThemeChoice initial;

  ThemeChoice? saved;

  @override
  Future<void> save(ThemeChoice choice) async => saved = choice;
}

/// Overridden in main() with the opened store.
final themeChoiceStoreProvider = Provider<ThemeChoiceStore>(
  (ref) => MemoryThemeChoiceStore(),
);

final themeChoiceProvider =
    NotifierProvider<ThemeChoiceController, ThemeChoice>(
      ThemeChoiceController.new,
    );

class ThemeChoiceController extends Notifier<ThemeChoice> {
  @override
  ThemeChoice build() => ref.read(themeChoiceStoreProvider).initial;

  /// Applies the choice at once, then saves it. A failed save is ignored:
  /// the choice still applies until the app closes.
  Future<void> choose(ThemeChoice choice) async {
    state = choice;
    try {
      await ref.read(themeChoiceStoreProvider).save(choice);
    } catch (_) {}
  }
}
