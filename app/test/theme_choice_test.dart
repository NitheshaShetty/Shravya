// The theme choice: reading, changing and saving (task C1).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shravya/src/theme/theme_choice.dart';

class _FailingStore implements ThemeChoiceStore {
  @override
  ThemeChoice get initial => ThemeChoice.light;

  @override
  Future<void> save(ThemeChoice choice) async => throw StateError('disk full');
}

ProviderContainer _container(ThemeChoiceStore store) {
  final c = ProviderContainer(
    overrides: [themeChoiceStoreProvider.overrideWithValue(store)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('parse', () {
    test('known values', () {
      for (final c in ThemeChoice.values) {
        expect(ThemeChoice.parse(c.name), c);
      }
    });
    test('missing or unknown gives System', () {
      expect(ThemeChoice.parse(null), ThemeChoice.system);
      expect(ThemeChoice.parse('banana'), ThemeChoice.system);
      expect(ThemeChoice.parse(''), ThemeChoice.system);
    });
  });

  group('controller', () {
    test('default is System', () {
      expect(
        _container(MemoryThemeChoiceStore()).read(themeChoiceProvider),
        ThemeChoice.system,
      );
    });

    test('starts from the stored choice', () {
      final c = _container(MemoryThemeChoiceStore(ThemeChoice.dark));
      expect(c.read(themeChoiceProvider), ThemeChoice.dark);
    });

    test('a choice applies at once and is saved', () async {
      final store = MemoryThemeChoiceStore();
      final c = _container(store);
      await c.read(themeChoiceProvider.notifier).choose(ThemeChoice.dark);
      expect(c.read(themeChoiceProvider), ThemeChoice.dark);
      expect(store.saved, ThemeChoice.dark);
    });

    test('a failed save keeps the new choice', () async {
      final c = _container(_FailingStore());
      await c.read(themeChoiceProvider.notifier).choose(ThemeChoice.dark);
      expect(c.read(themeChoiceProvider), ThemeChoice.dark);
    });
  });

  group('on the phone (shared_preferences)', () {
    void useStorage(Map<String, Object> data) {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData(data);
    }

    test('nothing stored gives System', () async {
      useStorage({});
      final store = await PrefsThemeChoiceStore.open();
      expect(store, isA<PrefsThemeChoiceStore>());
      expect(store.initial, ThemeChoice.system);
    });

    test('a stored value is read', () async {
      useStorage({PrefsThemeChoiceStore.key: 'light'});
      expect((await PrefsThemeChoiceStore.open()).initial, ThemeChoice.light);
    });

    test('a broken value gives System', () async {
      useStorage({PrefsThemeChoiceStore.key: 'banana'});
      expect((await PrefsThemeChoiceStore.open()).initial, ThemeChoice.system);
      useStorage({PrefsThemeChoiceStore.key: 42});
      expect((await PrefsThemeChoiceStore.open()).initial, ThemeChoice.system);
    });

    test('a saved choice is there after a restart', () async {
      useStorage({});
      await (await PrefsThemeChoiceStore.open()).save(ThemeChoice.dark);
      // A new store reads from the same storage, as after closing the app.
      expect((await PrefsThemeChoiceStore.open()).initial, ThemeChoice.dark);
      final raw = await SharedPreferencesAsync().getString(
        PrefsThemeChoiceStore.key,
      );
      expect(raw, 'dark');
    });
  });
}
