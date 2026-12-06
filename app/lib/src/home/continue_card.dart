// Home's "Continue listening" card (ST-17 spec 4.4, plan 3.4): the kept
// document, its saved place, Play, a progress bar and the voice. It uses the
// player's colours, as the mockup does.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../../l10n/app_localizations.dart';
import '../library/library.dart';
import '../library/library_store.dart' show shownTitle;
import '../preview/preview_controller.dart';
import '../reading/listening_bar.dart';
import '../reading/reading_controller.dart';
import '../reading/speed.dart';
import '../router.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../voices/voice_list.dart';
import '../voices/voice_state.dart';
import '../widgets/tab_page.dart';

/// The page and section the card shows: reading's place, or the start of
/// the "Start from" choice before any Play.
({int page, String? section}) cardPlace(
  Manifest map,
  ReadingState s,
  PreviewSettings settings,
) {
  if (s.position case final at?) return (page: at.page, section: at.section);
  if (settings.resolved case final r?) {
    return (page: r.start.page, section: r.start.section);
  }
  String? section;
  for (final x in map.sections) {
    if (x.startPage <= 1) section = x.id;
  }
  return (page: 1, section: section);
}

/// "3. Pricing · Page 42 of 120", "Page 42 of 120", or "Finished".
String placeLine(
  AppLocalizations l,
  Manifest map,
  ReadingState s,
  PreviewSettings settings,
) {
  if (s.status == ReadingStatus.finished) return l.continueFinished;
  final at = cardPlace(map, s, settings);
  final page = pageOf(l, map, at.page);
  final title = at.section == null ? null : map.section(at.section!)?.title;
  return title == null ? page : l.continuePlace(title, page);
}

/// The heading and the card; nothing until the document is open.
class ContinueListening extends ConsumerWidget {
  const ContinueListening({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doc = ref.watch(previewDocumentProvider).value;
    if (doc == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(l10n.continueTitle),
        const SizedBox(height: ShravyaSpace.m),
        ContinueCard(
          map: doc.map,
          title:
              ref.watch(documentTitleProvider) ??
              shownTitle(doc.map.title, doc.map.source.fileName),
        ),
      ],
    );
  }
}

class ContinueCard extends ConsumerWidget {
  const ContinueCard({super.key, required this.map, required this.title});

  final Manifest map;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final s = ref.watch(readingProvider);
    final settings = ref.watch(previewControllerProvider);
    final speed = ref.watch(speedProvider);
    final voice = ref.watch(documentVoiceProvider).value?.voice;
    final reading = ref.read(readingProvider.notifier);

    final place = placeLine(l10n, map, s, settings);
    final pages = map.totals.pages;
    final page = s.status == ReadingStatus.finished
        ? pages
        : cardPlace(map, s, settings).page;
    final progress = pages <= 0 ? 0.0 : (page / pages).clamp(0.0, 1.0);
    final name = voice == null ? null : voiceLabel(l10n, voice);
    final voiceLine = voice == null
        ? null
        : voice.readableName == null
        ? l10n.continueVoiceShort(name!, speedLabel(speed))
        : l10n.continueVoice(name!, voice.language, speedLabel(speed));

    final playing = s.active;
    void onPlay() {
      if (playing) {
        unawaited(reading.pause());
      } else {
        unawaited(reading.play());
        unawaited(context.push(Routes.player));
      }
    }

    void onOpen() => context.go(Routes.preview);

    final button = Semantics(
      container: true,
      button: true,
      label: playing ? l10n.continuePause : l10n.continueResume,
      onTap: onPlay,
      excludeSemantics: true,
      child: Material(
        color: PlayerColors.text,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPlay,
          child: SizedBox.square(
            dimension: ContinueSize.play,
            child: Icon(
              playing ? Icons.pause : Icons.play_arrow,
              color: PlayerColors.background,
              size: ContinueSize.playIcon,
            ),
          ),
        ),
      ),
    );

    final soft = text.bodyMedium!.copyWith(color: PlayerColors.textSoft);
    return Material(
      color: PlayerColors.background,
      borderRadius: BorderRadius.circular(ShravyaRadii.large),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Semantics(
            container: true,
            button: true,
            label: name == null
                ? l10n.continueCardLabelNoVoice(title, place)
                : l10n.continueCardLabel(title, place, name),
            onTap: onOpen,
            excludeSemantics: true,
            child: InkWell(
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.all(ShravyaSpace.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: ContinueSize.icon,
                          height: ContinueSize.icon,
                          decoration: BoxDecoration(
                            color: PlayerColors.raised,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.description_outlined,
                            color: PlayerColors.link,
                          ),
                        ),
                        const SizedBox(width: ShravyaSpace.m),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: withWeight(
                                  text.titleMedium!,
                                  600,
                                ).copyWith(color: PlayerColors.text),
                              ),
                              const SizedBox(height: ShravyaSpace.xs),
                              Text(place, style: soft),
                            ],
                          ),
                        ),
                        // Room for the Play button, which sits on top.
                        const SizedBox(
                          width: ContinueSize.play + ShravyaSpace.m,
                        ),
                      ],
                    ),
                    const SizedBox(height: ShravyaSpace.l),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: ContinueSize.bar,
                        backgroundColor: PlayerColors.line,
                        color: PlayerColors.amber,
                      ),
                    ),
                    if (voiceLine != null) ...[
                      const SizedBox(height: ShravyaSpace.m),
                      Text(voiceLine, style: soft),
                    ],
                  ],
                ),
              ),
            ),
          ),
          PositionedDirectional(
            top: ShravyaSpace.xl,
            end: ShravyaSpace.xl,
            child: button,
          ),
        ],
      ),
    );
  }
}

/// Sizes of the card, from the Home mockup.
abstract final class ContinueSize {
  static const double icon = 52;
  static const double play = 52;
  static const double playIcon = 28;
  static const double bar = 4;
}
