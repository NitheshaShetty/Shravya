// ST-29 C1 and C2: natural voices in the Voices tab, the voice pack card,
// and Settings' "Voice packs".
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/natural/catalog.dart';
import 'package:shravya/src/natural/downloader.dart';
import 'package:shravya/src/natural/natural_engine.dart';
import 'package:shravya/src/natural/pack_state.dart';
import 'package:shravya/src/natural/pack_store.dart';
import 'package:shravya/src/natural/routing_engine.dart';
import 'package:shravya/src/voices/choose_voice.dart';
import 'package:shravya/src/voices/saved_voice.dart';
import 'package:shravya/src/voices/voice_info.dart';
import 'package:shravya/src/voices/voice_list.dart';

import '../helpers.dart';
import '../voices/fake_engine.dart';
import 'fakes.dart';

final aditi = voice('Aditi', 'en-IN', name: 'Aditi', quality: 'normal');
final lekha = voice('Lekha', 'hi-IN', name: 'Lekha', quality: 'enhanced');

/// Packs counted as on the phone without their files.
class TestStore extends PackStore {
  TestStore(super.root, [Set<String>? have]) : have = have ?? {};
  final Set<String> have;
  int removed = 0;

  @override
  bool installed(Pack pack) => have.contains(pack.id);

  @override
  Future<void> remove(Pack pack) async {
    removed++;
    have.remove(pack.id);
  }
}

/// A download the test moves on by hand.
class TestDownloader extends PackDownloader {
  TestDownloader(TestStore super.store);
  final starts = <Pack>[];
  Completer<void>? running;
  void Function(int, int)? progress;
  DownloadCancel? cancel;

  @override
  int remaining(Pack pack) => pack.size;

  @override
  Future<void> download(
    Pack pack, {
    void Function(int done, int total)? progress,
    DownloadCancel? cancel,
  }) {
    starts.add(pack);
    this.progress = progress;
    this.cancel = cancel;
    return (running = Completer<void>()).future;
  }

  void finish(Pack pack) {
    (store as TestStore).have.add(pack.id);
    running!.complete();
  }
}

void main() {
  late Directory dir;
  late TestStore store;
  late TestDownloader downloader;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('natural-ui');
    store = TestStore(Directory('${dir.path}/voices'));
    downloader = TestDownloader(store);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> open(
    WidgetTester tester, {
    String tab = 'Voices',
    MemoryDefaultVoiceStore? voiceStore,
  }) async {
    // Tall, so every row is built (the list builds what fits).
    setPhone(tester, size: const Size(390, 2400));
    final engine = RoutingEngine(
      FakeEngine([aditi, lekha]),
      NaturalEngine(
        maker: FakeMaker(),
        player: FakeClips(),
        speechDir: Directory('${dir.path}/speech'),
        platform: TargetPlatform.android,
        installed: store.installed,
      ),
    );
    await pumpApp(
      tester,
      engine: engine,
      voiceStore: voiceStore,
      overrides: [
        naturalOfferProvider.overrideWithValue(naturalVoices),
        packStoreProvider.overrideWithValue(store),
        packDownloaderProvider.overrideWithValue(downloader),
      ],
    );
    await tapTab(tester, tab);
  }

  Future<void> chooseGroup(WidgetTester tester, String chip) async {
    final filter = find
        .ancestor(
          of: find.byType(ChoiceChip).first,
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(find.text(chip), 100, scrollable: filter);
    await tester.ensureVisible(find.text(chip));
    await tester.pumpAndSettle();
    await tester.tap(find.text(chip));
    await tester.pumpAndSettle();
  }

  group('C1 the voice list', () {
    testWidgets('Hindi: natural voices first, marked, with their maker', (
      tester,
    ) async {
      await open(tester);
      await chooseGroup(tester, 'Hindi (India) · 5');
      final rows = find.byType(VoiceRow);
      expect(rows, findsNWidgets(5));
      final first = tester.widget<VoiceRow>(rows.first);
      expect(first.voice.readableName, 'Ananya');
      expect(
        find.text('Hindi (India) · Natural · Female · Voice pack needed'),
        findsNWidgets(2),
      );
      expect(
        find.text('Hindi (India) · Natural · Male · Voice pack needed'),
        findsNWidgets(2),
      );
      expect(find.text('Voice by Kokoro'), findsWidgets);
      // The phone's voice comes last.
      expect(tester.widget<VoiceRow>(rows.last).voice.readableName, 'Lekha');
      // No sample button for a voice still to get: a download button.
      expect(find.byTooltip('Hear Ananya'), findsNothing);
      expect(find.byTooltip('Get the voice pack (189 MB)'), findsNWidgets(4));
    });

    testWidgets('a language only natural voices speak gets a chip', (
      tester,
    ) async {
      await open(tester);
      await chooseGroup(tester, 'Tamil (India) · 1');
      expect(find.text('Meena'), findsOneWidget);
      expect(find.text('Natural voices for Tamil'), findsOneWidget);
      expect(find.text('Voice by AI4Bharat, IIT Madras'), findsWidgets);
      expect(find.text('Get the voice pack (80 MB)'), findsOneWidget);
    });

    testWidgets('a voice still to get is never chosen: its pack is offered', (
      tester,
    ) async {
      final voices = MemoryDefaultVoiceStore();
      await open(tester, voiceStore: voices);
      await chooseGroup(tester, 'Tamil (India) · 1');
      await tester.tap(find.text('Meena'));
      await tester.pumpAndSettle();
      expect(downloader.starts, [rasaPack]);
      expect(voices.saved, isNull);
    });

    testWidgets('with the pack in place: a sample button, no card', (
      tester,
    ) async {
      store.have.add(kokoroHindiPack.id);
      await open(tester);
      await chooseGroup(tester, 'Hindi (India) · 5');
      expect(find.text('Hindi (India) · Natural · Female'), findsNWidgets(2));
      expect(find.byTooltip('Hear Ananya'), findsOneWidget);
      expect(find.text('Natural voices for Hindi'), findsNothing);
    });

    testWidgets('screen reader: what a voice to get does', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester);
      await chooseGroup(tester, 'Tamil (India) · 1');
      expect(
        find.bySemanticsLabel(
          'Meena, Tamil (India), natural voice. Get the voice pack, 80 MB',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('C2 the pack card', () {
    testWidgets('get, progress, Cancel', (tester) async {
      await open(tester);
      await chooseGroup(tester, 'Tamil (India) · 1');
      await tester.tap(find.text('Get the voice pack (80 MB)'));
      await tester.pump();
      expect(downloader.starts, [rasaPack]);
      downloader.progress!(40000000, rasaPack.size);
      await tester.pump();
      expect(find.text('Downloading: 40 of 80 MB'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      expect(downloader.cancel!.cancelled, isTrue);
      downloader.running!.completeError(
        const DownloadFailed(DownloadProblem.cancelled),
      );
      await tester.pumpAndSettle();
      expect(find.text('Get the voice pack (80 MB)'), findsOneWidget);
    });

    testWidgets('done: the voice can be heard and chosen', (tester) async {
      await open(tester);
      await chooseGroup(tester, 'Tamil (India) · 1');
      await tester.tap(find.text('Get the voice pack (80 MB)'));
      await tester.pump();
      downloader.finish(rasaPack);
      await tester.pumpAndSettle();
      expect(find.text('Natural voices for Tamil'), findsNothing);
      expect(find.byTooltip('Hear Meena'), findsOneWidget);
      expect(find.text('Tamil (India) · Natural · Female'), findsOneWidget);
    });

    for (final (problem, words) in [
      (
        const DownloadFailed(DownloadProblem.network),
        'The download stopped. Check the internet connection, then try again. '
            'It goes on from where it stopped.',
      ),
      (
        const DownloadFailed(DownloadProblem.space, '130000000'),
        'Not enough space. The voice pack needs 130 MB free.',
      ),
      (
        const DownloadFailed(DownloadProblem.damaged, 'model.onnx'),
        'The download was damaged and was removed. Try again.',
      ),
    ]) {
      testWidgets('${problem.problem.name}: said, with Try again', (
        tester,
      ) async {
        await open(tester);
        await chooseGroup(tester, 'Tamil (India) · 1');
        await tester.tap(find.text('Get the voice pack (80 MB)'));
        await tester.pump();
        downloader.running!.completeError(problem);
        await tester.pumpAndSettle();
        expect(find.text(words), findsOneWidget);
        await tester.tap(find.text('Try again'));
        await tester.pump();
        expect(downloader.starts, hasLength(2));
      });
    }
  });

  group('C2 Settings', () {
    testWidgets('none yet', (tester) async {
      await open(tester, tab: 'Settings');
      expect(find.text('VOICE PACKS'), findsOneWidget);
      expect(
        find.text(
          'No voice packs on this phone. Natural voices are offered in Voices.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a pack, its size, and Remove', (tester) async {
      store.have.add(rasaPack.id);
      await open(tester, tab: 'Settings');
      expect(
        find.text(
          'Bengali, Kannada, Malayalam, Marathi, Punjabi, Tamil, Telugu: 80 MB',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(store.removed, 1);
      expect(find.text('Remove'), findsNothing);
    });
  });

  group('the automatic choice', () {
    final ananya = nameVoices([naturalRawVoice(naturalVoices[0])]).first;
    final meena = nameVoices([
      naturalRawVoice(naturalVoices.firstWhere((v) => v.name == 'Meena')),
    ]).first;
    final phone = nameVoices([lekha, aditi]);

    test('a phone voice before a natural one', () {
      final c = chooseVoice(voices: [ananya, ...phone], documentLanguage: 'hi');
      expect(c.voice!.raw.id, lekha.id);
    });

    test('a natural voice when no phone voice speaks the language', () {
      final c = chooseVoice(voices: [meena, ...phone], documentLanguage: 'ta');
      expect(c.voice, meena);
      expect(c.reason, ChoiceReason.language);
    });

    test('never a natural voice for another language', () {
      final c = chooseVoice(
        voices: [meena, ...phone],
        documentLanguage: 'fr',
        phoneLocale: 'ta-IN',
      );
      expect(c.voice!.natural, isFalse);
    });
  });
}
