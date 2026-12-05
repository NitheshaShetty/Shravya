// The player's Text / Wave switch, kept on the phone (ST-14 spec 4.5,
// plan 3.9).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum PlayerView { wave, text }

/// Reads a kept value; anything unknown is Wave, the first choice.
PlayerView playerViewFrom(String? name) => PlayerView.values.firstWhere(
  (v) => v.name == name,
  orElse: () => PlayerView.wave,
);

abstract interface class PlayerViewStore {
  PlayerView get initial;
  Future<void> save(PlayerView view);
}

class PrefsPlayerViewStore implements PlayerViewStore {
  PrefsPlayerViewStore._(this._prefs);

  static const key = 'player_view';

  final SharedPreferencesWithCache _prefs;

  /// Opens the store. If it can't be opened, the choice is kept for this
  /// session only.
  static Future<PlayerViewStore> open() async {
    try {
      final prefs = await SharedPreferencesWithCache.create(
        cacheOptions: const SharedPreferencesWithCacheOptions(allowList: {key}),
      );
      return PrefsPlayerViewStore._(prefs);
    } catch (_) {
      return MemoryPlayerViewStore();
    }
  }

  @override
  PlayerView get initial {
    try {
      return playerViewFrom(_prefs.getString(key));
    } catch (_) {
      return PlayerView.wave;
    }
  }

  @override
  Future<void> save(PlayerView view) => _prefs.setString(key, view.name);
}

class MemoryPlayerViewStore implements PlayerViewStore {
  MemoryPlayerViewStore([this.initial = PlayerView.wave]);

  @override
  final PlayerView initial;

  PlayerView? saved;

  @override
  Future<void> save(PlayerView view) async => saved = view;
}

final playerViewStoreProvider = Provider<PlayerViewStore>(
  (ref) => MemoryPlayerViewStore(),
);

final playerViewProvider = NotifierProvider<PlayerViewController, PlayerView>(
  PlayerViewController.new,
);

class PlayerViewController extends Notifier<PlayerView> {
  @override
  PlayerView build() => ref.read(playerViewStoreProvider).initial;

  void set(PlayerView view) {
    if (view == state) return;
    state = view;
    ref.read(playerViewStoreProvider).save(view);
  }
}
