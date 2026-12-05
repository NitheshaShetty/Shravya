// ST-15 D1: reading in the background with the real engine and the real
// media service. Run with tool/nord_background_test.sh, which puts another
// app in front, turns the screen off, and presses the media keys with adb
// on a fixed timeline. This test starts reading, then only watches: no
// frames are pumped while the app is hidden.
//
// Times (minutes) come from --dart-define: BG_OTHER (another app in front,
// default 10) and BG_LOCKED (screen off, default 30). The script uses the
// same numbers.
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
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/player/player_actions.dart';
import 'package:shravya/src/player/player_view.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/reading/speed.dart';
import 'package:shravya/src/theme/theme_choice.dart';
import 'package:shravya/src/voices/saved_voice.dart';

import '../test/import/fakes.dart';
import '../test/preview/sample.dart';

const otherMinutes = int.fromEnvironment('BG_OTHER', defaultValue: 10);
const lockedMinutes = int.fromEnvironment('BG_LOCKED', defaultValue: 30);

/// The script's key presses after the locked time: pause, play, next,
/// previous, a few seconds apart (see the script).
const keysSeconds = 40;

class Sample {
  Sample(this.seconds, this.status, this.page, this.gaps);
  final int seconds;
  final ReadingStatus status;
  final int? page;

  /// How many gaps between chunks were measured so far.
  final int gaps;

  @override
  String toString() => '$seconds s ${status.name} p$page g$gaps';
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('reading goes on in the background', (tester) async {
    binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
    final l = AppLocalizationsEn();
    final media = await AudioService.init<ShravyaAudioHandler>(
      builder: () => ShravyaAudioHandler(MediaLabels.of(l)),
      config: mediaConfig(l),
    );
    // Long enough for the whole run (about 27 s of speech a page).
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
          importControllerProvider.overrideWith(
            () => FixedController(sampleReady(), []),
          ),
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
    ReadingState state() => c.read(readingProvider);

    // What happens from here is only watched.
    final samples = <Sample>[];
    final jumps = <String>[];
    final transitions = <String>[];
    final clock = Stopwatch()..start();
    c.listen(readingProvider.select((s) => s.status), (a, b) {
      transitions.add('${clock.elapsed.inSeconds} s ${a?.name} -> ${b.name}');
    });
    c.listen(playerActionsProvider, (_, j) {
      if (j != null) jumps.add('${clock.elapsed.inSeconds} s ${j.name}');
    });

    await tester.tap(find.text('Play'));
    for (var i = 0; i < 900 && state().status != ReadingStatus.playing; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(state().status, ReadingStatus.playing);
    clock.reset();
    // The script waits for this line.
    debugPrint('ST15 PLAYING');

    final gapList = c.read(readingProvider.notifier).gaps;
    final timer = Timer.periodic(const Duration(seconds: 15), (_) {
      final s = state();
      samples.add(
        Sample(
          clock.elapsed.inSeconds,
          s.status,
          s.position?.page,
          gapList.length,
        ),
      );
    });
    final gapsAtStart = gapList.length;
    final otherEnd = otherMinutes * 60;
    final lockedEnd = otherEnd + lockedMinutes * 60;
    final keysEnd = lockedEnd + keysSeconds;
    await Future<void>.delayed(Duration(seconds: keysEnd + 20));
    timer.cancel();

    final gaps = c.read(readingProvider.notifier).gaps;
    final maxGap = gaps.isEmpty ? 0 : gaps.reduce((a, b) => a > b ? a : b);
    List<Sample> during(int from, int to) =>
        samples.where((s) => s.seconds > from && s.seconds <= to).toList();
    bool allPlaying(List<Sample> l) =>
        l.isNotEmpty && l.every((s) => s.status == ReadingStatus.playing);
    int pagesRead(List<Sample> l) =>
        l.isEmpty ? 0 : (l.last.page ?? 0) - (l.first.page ?? 0);

    final other = during(10, otherEnd);
    final locked = during(otherEnd + 10, lockedEnd);
    // The gaps measured in each part, by the sample counts.
    List<int> gapsIn(List<Sample> l, int from) {
      if (l.isEmpty) return const [];
      final a = from;
      final b = l.last.gaps;
      return gaps.sublist(a.clamp(0, gaps.length), b.clamp(0, gaps.length));
    }

    int top(List<int> l) => l.isEmpty ? 0 : l.reduce((a, b) => a > b ? a : b);
    final otherGaps = gapsIn(other, gapsAtStart);
    final lockedGaps = gapsIn(locked, other.isEmpty ? 0 : other.last.gaps);
    List<int> worst(List<int> l) => ([...l]..sort()).reversed.take(5).toList();
    final result = {
      'otherMinutes': otherMinutes,
      'lockedMinutes': lockedMinutes,
      'otherAllPlaying': allPlaying(other),
      'otherPages': pagesRead(other),
      'lockedAllPlaying': allPlaying(locked),
      'lockedPages': pagesRead(locked),
      'gaps': gaps.length,
      'maxGapMs': maxGap,
      'otherMaxGapMs': top(otherGaps),
      'otherWorstGaps': worst(otherGaps),
      'lockedMaxGapMs': top(lockedGaps),
      'lockedWorstGaps': worst(lockedGaps),
      'over150': gaps.where((g) => g > 150).length,
      'allWorstGaps': worst(gaps),
      'jumps': jumps,
      'transitions': transitions,
      'endStatus': state().status.name,
      'samples': samples.map((s) => '$s').toList(),
    };
    binding.reportData = {'st15_d1': result};
    debugPrint('ST-15 D1 ${{...result, 'samples': samples.length}}');

    await c.read(readingProvider.notifier).stop();

    expect(allPlaying(other), isTrue, reason: 'another app in front');
    expect(pagesRead(other), greaterThan(0));
    expect(allPlaying(locked), isTrue, reason: 'screen off');
    expect(pagesRead(locked), greaterThan(0));
    expect(maxGap, lessThanOrEqualTo(150));
    // The keys: pause and play, then forward and back.
    expect(
      transitions.any((t) => t.endsWith('playing -> paused')),
      isTrue,
      reason: 'play-pause key paused',
    );
    expect(jumps.any((j) => j.endsWith('forward')), isTrue);
    expect(jumps.any((j) => j.endsWith('back')), isTrue);
  });
}
