// Reading speed: the steps, the engine rates, and the kept speed (ST-13
// spec 4.5, plan 3.3 and 3.4).
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The speed steps (PRD 8.7).
const speedSteps = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

/// iOS rates, one per step. 0.5 is iOS's normal speed; the rest is a first
/// guess, to tune on an iPhone (plan risk 7).
const _iosRates = [0.38, 0.44, 0.5, 0.53, 0.56, 0.59, 0.62];

/// The nearest step to [speed].
double nearestStep(double speed) {
  var best = speedSteps.first;
  for (final s in speedSteps) {
    if ((s - speed).abs() < (best - speed).abs()) best = s;
  }
  return best;
}

/// The `flutter_tts` rate for [speed]. Android: the plugin doubles the
/// rate, and Android's 1.0 is its normal speed, so 1.0x is 0.5. iOS: the
/// table above.
double engineRate(double speed, [TargetPlatform? platform]) {
  final step = nearestStep(speed);
  return switch (platform ?? defaultTargetPlatform) {
    TargetPlatform.iOS ||
    TargetPlatform.macOS => _iosRates[speedSteps.indexOf(step)],
    _ => step / 2,
  };
}

/// The speed step [rate] stands for: the reverse of [engineRate].
double speedOfRate(double rate, [TargetPlatform? platform]) {
  return switch (platform ?? defaultTargetPlatform) {
    TargetPlatform.iOS || TargetPlatform.macOS => () {
      var best = 0;
      for (var i = 0; i < _iosRates.length; i++) {
        if ((_iosRates[i] - rate).abs() < (_iosRates[best] - rate).abs()) {
          best = i;
        }
      }
      return speedSteps[best];
    }(),
    _ => nearestStep(rate * 2),
  };
}

/// "1.25x", "1x", "0.5x".
String speedLabel(double speed) {
  final s = nearestStep(speed);
  final text = s == s.roundToDouble()
      ? s.toStringAsFixed(0)
      : s.toString().replaceFirst(RegExp(r'0+$'), '');
  return '${text}x';
}

/// Where the reading speed is kept. [initial] is read before the first
/// frame; 1.0 when nothing is kept.
abstract interface class SpeedStore {
  double get initial;
  Future<void> save(double speed);
}

class PrefsSpeedStore implements SpeedStore {
  PrefsSpeedStore._(this._prefs);

  static const key = 'reading_speed';

  final SharedPreferencesWithCache _prefs;

  /// Opens the store. If it can't be opened, the speed is kept for this
  /// session only.
  static Future<SpeedStore> open() async {
    try {
      final prefs = await SharedPreferencesWithCache.create(
        cacheOptions: const SharedPreferencesWithCacheOptions(allowList: {key}),
      );
      return PrefsSpeedStore._(prefs);
    } catch (_) {
      return MemorySpeedStore();
    }
  }

  @override
  double get initial {
    try {
      final v = _prefs.getDouble(key);
      return v == null ? 1.0 : nearestStep(v);
    } catch (_) {
      return 1.0;
    }
  }

  @override
  Future<void> save(double speed) => _prefs.setDouble(key, speed);
}

/// Keeps the speed in memory only (tests, and the fallback).
class MemorySpeedStore implements SpeedStore {
  MemorySpeedStore([this.initial = 1.0]);

  @override
  final double initial;

  double? saved;

  @override
  Future<void> save(double speed) async => saved = speed;
}

/// Overridden in main() with the opened store.
final speedStoreProvider = Provider<SpeedStore>((ref) => MemorySpeedStore());

/// The reading speed, kept on the phone (spec 4.5, Q5).
final speedProvider = NotifierProvider<SpeedController, double>(
  SpeedController.new,
);

class SpeedController extends Notifier<double> {
  @override
  double build() => ref.read(speedStoreProvider).initial;

  void set(double speed) {
    final step = nearestStep(speed);
    if (step == state) return;
    state = step;
    ref.read(speedStoreProvider).save(step);
  }
}
