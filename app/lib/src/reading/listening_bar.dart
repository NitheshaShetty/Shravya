// The listening bar in the preview (ST-13 spec 4.7, plan 3.5): Play, then
// Pause / Resume, Stop, the speed, where it is reading, and the notes.
// Play and the "where" line open the player (ST-14).
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../../l10n/app_localizations.dart';
import '../preview/preview_controller.dart';
import '../router.dart';
import '../theme/tokens.dart';
import 'reading_controller.dart';
import 'speed.dart';

/// "Play", or what the kept scope plays (ST-11).
String playLabel(AppLocalizations l, Manifest map, PreviewSettings settings) {
  if (settings.resolved == null) return l.readingPlay;
  switch (settings.scope) {
    case SectionOnlyScope(:final section):
      final title = map.section(section)?.title;
      return title == null ? l.readingPlay : l.readingPlaySectionOnly(title);
    case PageRangeScope(:final startPage, :final endPage):
      return startPage == endPage
          ? l.readingPlayPage(startPage)
          : l.readingPlayPages(startPage, endPage);
    case WholeScope() || StartFromScope():
      return l.readingPlay;
  }
}

/// "Page 12 of 120", "Page 12 of about 34", "Virtual page 12 of 40".
String pageOf(AppLocalizations l, Manifest map, int page) {
  final n = map.totals.pages;
  return switch (map.pageKind) {
    PageKind.pdf => l.readingPageOf(page, n),
    PageKind.approximate => l.readingPageOfApprox(page, n),
    PageKind.virtual => l.readingPageOfVirtual(page, n),
  };
}

/// Where it is reading: the page, and the section when there is one.
String whereLine(AppLocalizations l, Manifest map, Position at) {
  final page = pageOf(l, map, at.page);
  final title = at.section == null ? null : map.section(at.section!)?.title;
  return title == null ? page : l.readingWhere(page, title);
}

/// What was read, when reading finished.
String finishedLine(AppLocalizations l, Manifest map, ReadingState s) {
  switch (s.scope) {
    case SectionOnlyScope(:final section):
      final title = map.section(section)?.title;
      return title == null
          ? l.readingFinished
          : l.readingFinishedSection(title);
    case PageRangeScope(:final startPage, :final endPage):
      return startPage == endPage
          ? l.readingFinishedPage(startPage)
          : l.readingFinishedPages(startPage, endPage);
    default:
      return l.readingFinished;
  }
}

/// The note under the buttons: finished, failed, or pages skipped.
String? noteLine(AppLocalizations l, Manifest map, ReadingState s) {
  switch (s.status) {
    case ReadingStatus.finished:
      return finishedLine(l, map, s);
    case ReadingStatus.failed:
      return s.network ? l.voicesSampleNetwork : l.readingFailed;
    case ReadingStatus.playing || ReadingStatus.paused:
      if (s.movedTo case final page?) return l.resumePlaceMoved(page);
      switch (s.notice) {
        case ReadingNotice.naturalStopped:
          return l.readingNaturalStopped;
        case ReadingNotice.slow:
          return l.readingNaturalSlow(
            speedLabel(s.slowAt ?? 1),
            speedLabel(s.worksAt ?? 1),
          );
        case null:
          break;
      }
      final k = s.skipped;
      if (k == null) return null;
      return k.first == k.last
          ? l.readingSkippedPage(k.first)
          : l.readingSkippedPages(k.first, k.last);
    case ReadingStatus.idle || ReadingStatus.starting:
      return null;
  }
}

/// Pinned at the bottom of the preview, so Pause is always in reach while
/// the text follows the reading.
class ListeningBar extends ConsumerWidget {
  const ListeningBar({super.key, required this.map, this.onBackToText});

  final Manifest map;

  /// Shown as "Back to where it's reading" when the user has scrolled away.
  final VoidCallback? onBackToText;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    final s = ref.watch(readingProvider);
    final settings = ref.watch(previewControllerProvider);
    final speed = ref.watch(speedProvider);
    final reading = ref.read(readingProvider.notifier);
    final note = noteLine(l10n, map, s);
    final started =
        s.status == ReadingStatus.starting ||
        s.status == ReadingStatus.playing ||
        s.status == ReadingStatus.paused;

    final Widget main;
    if (s.active) {
      main = _labelled(
        l10n.readingPauseLabel,
        reading.pause,
        FilledButton.icon(
          onPressed: reading.pause,
          icon: const Icon(Icons.pause),
          label: Text(l10n.readingPause),
        ),
      );
    } else if (s.status == ReadingStatus.paused ||
        (s.status == ReadingStatus.failed && s.position != null)) {
      main = _labelled(
        l10n.readingResumeLabel,
        reading.play,
        FilledButton.icon(
          onPressed: reading.play,
          icon: const Icon(Icons.play_arrow),
          label: Text(l10n.readingResume),
        ),
      );
    } else {
      main = FilledButton.icon(
        onPressed: () {
          unawaited(reading.play());
          unawaited(context.push(Routes.player));
        },
        icon: const Icon(Icons.play_arrow),
        label: Text(
          s.status == ReadingStatus.finished
              ? l10n.readingPlayAgain
              : playLabel(l10n, map, settings),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.card,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: ConstrainedBox(
        // Large text: the bar never takes more than 40% of the screen.
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.4,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            ShravyaSpace.screen,
            ShravyaSpace.m,
            ShravyaSpace.screen,
            ShravyaSpace.m,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (onBackToText != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, ShravyaSize.minTouch),
                    ),
                    onPressed: onBackToText,
                    icon: const Icon(Icons.vertical_align_center),
                    label: Text(l10n.readingBackToText),
                  ),
                ),
              if (started || s.position != null) ...[
                Semantics(
                  container: true,
                  button: true,
                  hint: l10n.playerOpen,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(ShravyaRadii.small),
                    onTap: () => context.push(Routes.player),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: ShravyaSize.minTouch,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              s.position == null
                                  ? l10n.readingStarting
                                  : whereLine(l10n, map, s.position!),
                              style: text.bodyLarge!.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Icon(Icons.keyboard_arrow_up, color: colors.text),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: ShravyaSpace.xs),
              ],
              Wrap(
                spacing: ShravyaSpace.s,
                runSpacing: ShravyaSpace.s,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  main,
                  if (started || s.status == ReadingStatus.failed)
                    _labelled(
                      l10n.readingStopLabel,
                      reading.stop,
                      OutlinedButton.icon(
                        onPressed: reading.stop,
                        icon: const Icon(Icons.stop),
                        label: Text(l10n.readingStop),
                      ),
                    ),
                  SpeedMenu(speed: speed),
                ],
              ),
              if (note != null) ...[
                const SizedBox(height: ShravyaSpace.s),
                Semantics(
                  liveRegion: true,
                  child: Text(note, style: text.bodyLarge),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// A button that a screen reader names with [label] instead of its text.
  static Widget _labelled(String label, VoidCallback onTap, Widget button) =>
      Semantics(
        container: true,
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: button,
      );
}

/// The speed and its menu of the seven steps (ST-13 spec 4.5); the player
/// (ST-14) shows it as an outlined button.
class SpeedMenu extends ConsumerWidget {
  const SpeedMenu({super.key, required this.speed, this.outlined = false});

  final double speed;
  final bool outlined;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final label = speedLabel(speed);
    return MenuAnchor(
      menuChildren: [
        for (final step in speedSteps)
          MenuItemButton(
            style: MenuItemButton.styleFrom(
              minimumSize: const Size(96, ShravyaSize.minTouch),
            ),
            leadingIcon: step == speed
                ? const Icon(Icons.check)
                : const SizedBox(width: 24),
            onPressed: () => ref.read(speedProvider.notifier).set(step),
            child: Text(speedLabel(step)),
          ),
      ],
      builder: (context, menu, _) => Semantics(
        container: true,
        button: true,
        label: l10n.readingSpeedLabel(label),
        excludeSemantics: true,
        onTap: () => menu.isOpen ? menu.close() : menu.open(),
        child: outlined
            ? OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(96, PlayerSize.optionHeight),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(ShravyaRadii.small),
                  ),
                ),
                onPressed: () => menu.isOpen ? menu.close() : menu.open(),
                child: Text(label),
              )
            : TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(
                    ShravyaSize.minTouch,
                    ShravyaSize.minTouch,
                  ),
                ),
                onPressed: () => menu.isOpen ? menu.close() : menu.open(),
                child: Text(label),
              ),
      ),
    );
  }
}
