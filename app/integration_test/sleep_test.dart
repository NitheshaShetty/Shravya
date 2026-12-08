// ST-19 D2: a 2-minute sleep timer with the screen locked, 5 times, with
// the real engine and media service. Run with tool/nord_sleep_test.sh,
// which turns the screen off once reading has started.
import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/l10n/app_localizations_en.dart';
import 'package:shravya/src/app.dart';
import 'package:shravya/src/background/audio_focus.dart';
import 'package:shravya/src/background/media_controls.dart';
import 'package:shravya/src/background/silence.dart';
import 'package:shravya/src/player/player_view.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/reading/speed.dart';
import 'package:shravya/src/sleep/sleep_timer.dart';
import 'package:shravya/src/theme/theme_choice.dart';
import 'package:shravya/src/voices/saved_voice.dart';

import '../test/import/fakes.dart';
import '../test/preview/sample.dart';

const runs = int.fromEnvironment('SLEEP_RUNS', defaultValue: 5);
const minutes = 2;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the sleep timer stops reading, screen locked', (tester) async {
    binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
    final l = AppLocalizationsEn();
    final media = await AudioService.init<ShravyaAudioHandler>(
      builder: () => ShravyaAudioHandler(MediaLabels.of(l)),
      config: mediaConfig(l),
    );
    final doc = sampleDoc(pages: 200);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          themeChoiceStoreProvider.overrideWithValue(MemoryThemeChoiceStore()),
          defaultVoiceStoreProvider.overrideWithValue(
            MemoryDefaultVoiceStore(),
          ),
          speedStoreProvider.overrideWithValue(MemorySpeedStore()),
          playerViewStoreProvider.overrideWithValue(MemoryPlayerViewStore()),
          ...fixedImport(sampleReady(), []),
          previewDocumentProvider.overrideWith((ref) => doc),
          mediaControlsProvider.overrideWithValue(media),
          audioFocusProvider.overrideWithValue(SessionAudioFocus()),
          silenceProvider.overrideWithValue(LoopedSilence()),
        ],
        child: const ShravyaApp(),
      ),
    );
    await tester.pumpAndSettle();
    GoRouterHelper(tester.element(find.byType(NavigationBar)))
        .go('/home/preview');
    for (var i = 0; i < 300 && find.text('Play').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final c = ProviderScope.containerOf(
      tester.element(find.byType(ShravyaApp)),
    );
    final reading = c.read(readingProvider.notifier);
    ReadingStatus status() => c.read(readingProvider).status;

    /// Waits without frames: the app is hidden.
    Future<bool> until(ReadingStatus s, Duration most) async {
      final end = DateTime.now().add(most);
      while (status() != s && DateTime.now().isBefore(end)) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      return status() == s;
    }

    await tester.tap(find.text('Play'));
    for (var i = 0; i < 900 && status() != ReadingStatus.playing; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(status(), ReadingStatus.playing);
    // The script waits for this line, then turns the screen off.
    debugPrint('ST19 PLAYING');
    await Future<void>.delayed(const Duration(seconds: 10));

    // Seconds after (or before, negative) the timer's time.
    final late = <double>[];
    for (var i = 0; i < runs; i++) {
      if (status() != ReadingStatus.playing) {
        unawaited(reading.play());
        expect(
          await until(ReadingStatus.playing, const Duration(seconds: 20)),
          isTrue,
          reason: 'run ${i + 1}: Play',
        );
      }
      final start = DateTime.now();
      c.read(sleepTimerProvider.notifier).set(const SleepMinutes(minutes));
      final slept = await until(
        ReadingStatus.paused,
        const Duration(minutes: minutes, seconds: 60),
      );
      final took = DateTime.now().difference(start).inMilliseconds / 1000;
      late.add(slept ? took - minutes * 60 : double.maxFinite);
      debugPrint('ST19 run ${i + 1}: ${slept ? late.last : 'did not stop'}');
      if (slept) expect(c.read(sleepTimerProvider).choice, isNull);
      await Future<void>.delayed(const Duration(seconds: 3));
    }
    final result = {'runs': runs, 'lateSeconds': late};
    binding.reportData = {'sleep': result};
    debugPrint('ST-19 D2 $result');
    await reading.stop();
    for (final s in late) {
      // The last sentence may end a little before the time (spec 4.4).
      expect(s, inInclusiveRange(-15, 16));
    }
  }, timeout: const Timeout(Duration(minutes: 30)));
}
