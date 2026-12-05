// Reading speed (ST-13 task B2, spec 4.5).
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shravya/src/reading/speed.dart';

void main() {
  test('seven steps, 0.5x to 2.0x', () {
    expect(speedSteps, [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0]);
    expect(speedSteps.map(speedLabel), [
      '0.5x',
      '0.75x',
      '1x',
      '1.25x',
      '1.5x',
      '1.75x',
      '2x',
    ]);
    expect(nearestStep(1.3), 1.25);
    expect(nearestStep(9), 2.0);
  });

  test('Android: 1.0x is the plugin rate 0.5 (it doubles it)', () {
    expect(speedSteps.map((s) => engineRate(s, TargetPlatform.android)), [
      0.25,
      0.375,
      0.5,
      0.625,
      0.75,
      0.875,
      1.0,
    ]);
  });

  test('iOS: 1.0x is 0.5, the steps rise evenly around it', () {
    final rates = [
      for (final s in speedSteps) engineRate(s, TargetPlatform.iOS),
    ];
    expect(rates[2], 0.5);
    for (var i = 1; i < rates.length; i++) {
      expect(rates[i], greaterThan(rates[i - 1]));
    }
    expect(rates.first, greaterThan(0));
    expect(rates.last, lessThan(1));
  });

  group('kept speed', () {
    void useStorage(Map<String, Object> data) {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData(data);
    }

    test('1.0x when nothing is kept', () async {
      useStorage({});
      expect((await PrefsSpeedStore.open()).initial, 1.0);
    });

    test('a chosen speed is there after a restart', () async {
      useStorage({});
      final first = ProviderContainer(
        overrides: [
          speedStoreProvider.overrideWithValue(await PrefsSpeedStore.open()),
        ],
      );
      first.read(speedProvider.notifier).set(1.5);
      expect(first.read(speedProvider), 1.5);
      await Future<void>.delayed(Duration.zero);
      first.dispose();
      final again = ProviderContainer(
        overrides: [
          speedStoreProvider.overrideWithValue(await PrefsSpeedStore.open()),
        ],
      );
      expect(again.read(speedProvider), 1.5);
      again.dispose();
    });

    test('an odd kept value reads as the nearest step', () async {
      useStorage({PrefsSpeedStore.key: 1.6});
      expect((await PrefsSpeedStore.open()).initial, 1.5);
    });
  });
}
