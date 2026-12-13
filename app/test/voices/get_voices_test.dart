// "Get more voices": the download screen first, then the speech settings,
// then nothing (ST-26 task A2, plan 3.1).
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/voices/get_voices.dart';

import 'fake_engine.dart';

class FakeOpener implements ScreenOpener {
  /// The screens that exist, as "action package".
  final screens = <String>{};

  /// Throw on these calls.
  bool canOpenFails = false;
  bool openFails = false;
  final opened = <String>[];

  @override
  Future<bool> canOpen(String action, {String? package}) async {
    if (canOpenFails) throw Exception('no answer');
    return screens.contains('$action $package');
  }

  @override
  Future<void> open(String action, {String? package}) async {
    if (openFails) throw Exception('no screen');
    opened.add('$action $package');
  }
}

void main() {
  const google = 'com.google.android.tts';

  test("the engine's download screen, when it has one", () async {
    final opener = FakeOpener()..screens.add('$installVoicesAction $google');
    final result = await openVoiceDownload(FakeEngine([]), opener);
    expect(result, OpenedScreen.download);
    expect(opener.opened, ['$installVoicesAction $google']);
  });

  test("the engine's own package is asked for", () async {
    final engine = FakeEngine([])..engine = 'com.samsung.SMT';
    final opener = FakeOpener()
      ..screens.add('$installVoicesAction com.samsung.SMT');
    expect(await openVoiceDownload(engine, opener), OpenedScreen.download);
    expect(opener.opened.single, endsWith('com.samsung.SMT'));
  });

  test('the speech settings when there is no download screen', () async {
    final opener = FakeOpener();
    expect(
      await openVoiceDownload(FakeEngine([]), opener),
      OpenedScreen.settings,
    );
    expect(opener.opened, ['$speechSettingsAction null']);
  });

  test('the speech settings when the engine is not known', () async {
    final engine = FakeEngine([])..engine = null;
    final opener = FakeOpener()..screens.add('$installVoicesAction $google');
    expect(await openVoiceDownload(engine, opener), OpenedScreen.settings);
  });

  test('the speech settings when the check fails', () async {
    final opener = FakeOpener()..canOpenFails = true;
    expect(
      await openVoiceDownload(FakeEngine([]), opener),
      OpenedScreen.settings,
    );
  });

  test('nothing, and no crash, when no screen opens', () async {
    final opener = FakeOpener()..openFails = true;
    expect(await openVoiceDownload(FakeEngine([]), opener), OpenedScreen.none);
  });

  test('nothing, and no crash, when the download screen fails too', () async {
    final opener = FakeOpener()
      ..screens.add('$installVoicesAction $google')
      ..openFails = true;
    expect(await openVoiceDownload(FakeEngine([]), opener), OpenedScreen.none);
  });
}
