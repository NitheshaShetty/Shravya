// The player (ST-14 spec 4.1 to 4.11, plan 3.6): where reading is, the
// Text or Wave view, and the controls. Dark in both app themes.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../library/library.dart';
import '../../l10n/app_localizations.dart';
import '../go_to/go_to_sheet.dart';
import '../go_to/jumped_banner.dart';
import '../preview/preview_controller.dart';
import '../preview/preview_document.dart';
import '../reading/listening_bar.dart';
import '../reading/reading_controller.dart';
import '../reading/speed.dart';
import '../sleep/sleep_sheet.dart';
import '../start_from/section_facts.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../voices/voice_list.dart';
import '../voices/voice_state.dart';
import 'jumps.dart';
import 'player_actions.dart';
import 'player_view.dart';
import 'text_panel.dart';
import 'text_walker.dart';
import 'wave_panel.dart';

/// The player's page: slides up, or just appears with reduced motion.
Page<void> playerPage(LocalKey key) => CustomTransitionPage<void>(
  key: key,
  child: const PlayerScreen(),
  transitionsBuilder: (context, animation, _, child) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return SlideTransition(
      position: animation.drive(
        Tween(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
      ),
      child: child,
    );
  },
);

/// The index in [sections] of the section that holds [at], or -1.
int sectionIndex(List<Section> sections, Position at) {
  var i = -1;
  for (var k = 0; k < sections.length; k++) {
    if (compareAt(sections[k].startBlock, 0, at.block, at.offset) > 0) break;
    i = k;
  }
  return i;
}

/// The last page of a section (ST-11's rule), worked out once.
final _sectionEndProvider = FutureProvider.family<int?, String>((
  ref,
  id,
) async {
  final doc = ref.watch(previewDocumentProvider).value;
  final section = doc?.map.section(id);
  if (doc == null || section == null) return null;
  return sectionEndPage(doc.map, PreviewChunkSource(doc), section);
});

class PlayerScreen extends ConsumerWidget {
  const PlayerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The document went away under the player: close it (spec 5).
    ref.listen(previewDocumentProvider, (_, next) {
      if (next.hasValue && next.value == null && context.canPop()) {
        context.pop();
      }
    });
    final doc = ref.watch(previewDocumentProvider).value;
    return Theme(
      data: playerTheme(),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: PlayerColors.background,
        ),
        child: Scaffold(
          backgroundColor: PlayerColors.background,
          body: SafeArea(
            child: doc == null ? const SizedBox.shrink() : _Body(map: doc.map),
          ),
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.map});

  final Manifest map;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final media = MediaQuery.of(context);
    // Large text or a short screen: the whole player scrolls (spec 4.11).
    final compact = media.textScaler.scale(1) > 1.3 || media.size.height < 600;
    final view = ref.watch(playerViewProvider);
    final middle = view == PlayerView.text
        ? const TextPanel()
        : const WavePanel();
    final top = [
      const _Header(),
      const JumpedBanner(),
      _Where(map: map),
      const SizedBox(height: ShravyaSpace.xl),
    ];
    final bottom = [
      const SizedBox(height: ShravyaSpace.xl),
      _Progress(map: map),
      const _Controls(),
      _Options(map: map),
      _Note(map: map),
      const SizedBox(height: ShravyaSpace.l),
    ];
    if (compact) {
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...top,
            SizedBox(height: PlayerSize.waveFrame + 80, child: middle),
            ...bottom,
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...top,
        Expanded(child: middle),
        ...bottom,
      ],
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final view = ref.watch(playerViewProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ShravyaSpace.s,
        ShravyaSpace.s,
        ShravyaSpace.s,
        0,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: l10n.playerMinimise,
            onPressed: () => context.pop(),
            icon: const Icon(Icons.keyboard_arrow_down),
            color: PlayerColors.text,
          ),
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _ViewSwitch(view: view),
              ),
            ),
          ),
          const _MoreMenu(),
        ],
      ),
    );
  }
}

class _ViewSwitch extends ConsumerWidget {
  const _ViewSwitch({required this.view});

  final PlayerView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    Widget option(PlayerView v, IconData icon, String label) {
      final on = v == view;
      final colour = on ? PlayerColors.background : PlayerColors.textSoft;
      return Semantics(
        button: true,
        selected: on,
        inMutuallyExclusiveGroup: true,
        child: Material(
          color: on ? PlayerColors.text : Colors.transparent,
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => ref.read(playerViewProvider.notifier).set(v),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: ShravyaSize.minTouch,
                minWidth: ShravyaSize.minTouch,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 16, color: colour),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: text.labelLarge!.copyWith(
                        color: colour,
                        fontSize: ShravyaText.small,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Semantics(
      container: true,
      label: l10n.playerViewGroup,
      child: DecoratedBox(
        decoration: const ShapeDecoration(
          color: PlayerColors.raised,
          shape: StadiumBorder(),
        ),
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              option(PlayerView.text, Icons.notes, l10n.playerViewText),
              const SizedBox(width: 2),
              option(PlayerView.wave, Icons.graphic_eq, l10n.playerViewWave),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoreMenu extends ConsumerWidget {
  const _MoreMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final voice = ref.watch(documentVoiceProvider).value?.voice;
    final label = voice == null ? null : voiceLabel(l10n, voice);
    final line = voice == null
        ? null
        : voice.readableName == null
        ? label!
        : l10n.previewVoiceLine(label!, voice.language);
    return MenuAnchor(
      style: const MenuStyle(
        backgroundColor: WidgetStatePropertyAll(PlayerColors.raised),
      ),
      menuChildren: [
        if (line != null)
          MenuItemButton(
            style: MenuItemButton.styleFrom(
              minimumSize: const Size(200, ShravyaSize.minTouch),
              disabledForegroundColor: PlayerColors.textSoft,
            ),
            leadingIcon: const Icon(Icons.record_voice_over_outlined),
            child: Text(l10n.playerReadBy(line)),
          ),
        MenuItemButton(
          style: MenuItemButton.styleFrom(
            minimumSize: const Size(200, ShravyaSize.minTouch),
            foregroundColor: PlayerColors.text,
          ),
          leadingIcon: const Icon(Icons.stop),
          onPressed: () {
            unawaited(ref.read(readingProvider.notifier).stop());
            if (context.canPop()) context.pop();
          },
          child: Text(l10n.readingStopLabel),
        ),
      ],
      builder: (context, menu, _) => IconButton(
        tooltip: l10n.playerMore,
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
        icon: const Icon(Icons.more_horiz),
        color: PlayerColors.text,
      ),
    );
  }
}

class _Where extends ConsumerWidget {
  const _Where({required this.map});

  final Manifest map;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final at = playerPlace(ref);
    final sections = map.sections;
    final i = at == null ? -1 : sectionIndex(sections, at);
    final pending = ref.watch(playerActionsProvider) != null;
    final title = ref.watch(documentTitleProvider) ?? map.title;
    return AnimatedOpacity(
      opacity: pending ? 0.6 : 1,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 120),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          ShravyaSpace.screen,
          ShravyaSpace.xxl,
          ShravyaSpace.screen,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (i >= 0) ...[
              Text(
                l10n.playerSectionOf(i + 1, sections.length).toUpperCase(),
                style: text.labelMedium!.copyWith(color: PlayerColors.amber),
              ),
              const SizedBox(height: 6),
            ],
            Semantics(
              header: true,
              child: Text(
                i >= 0 ? sections[i].title : title,
                style: shravyaStyle(
                  family: ShravyaFonts.heading,
                  size: PlayerSize.heading,
                  weight: 800,
                  color: PlayerColors.text,
                  height: 1.15,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              at == null
                  ? title
                  : l10n.playerTitleLine(title, pageOf(l10n, map, at.page)),
              style: text.bodyLarge!.copyWith(color: PlayerColors.textSoft),
            ),
          ],
        ),
      ),
    );
  }
}

class _Progress extends ConsumerWidget {
  const _Progress({required this.map});

  final Manifest map;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final at = playerPlace(ref);
    if (at == null) return const SizedBox.shrink();
    final reading = ref.watch(readingProvider);
    final kept = ref.watch(previewControllerProvider);
    final resolved = ref.read(readingProvider.notifier).resolved;
    final scope = resolved != null ? reading.scope : kept.scope;
    final edges = ScopeEdges.of(scope, resolved ?? kept.resolved);
    final first = edges.firstPage ?? 1;
    final last = edges.lastPage ?? map.totals.pages;
    final fraction = last <= first
        ? 1.0
        : ((at.page - first) / (last - first)).clamp(0.0, 1.0);
    final i = sectionIndex(map.sections, at);
    final String? end;
    if (scope is PageRangeScope) {
      end = l10n.playerRangeEnds(scope.endPage);
    } else if (i >= 0) {
      final page = ref.watch(_sectionEndProvider(map.sections[i].id)).value;
      end = page == null ? null : l10n.playerSectionEnds(page);
    } else {
      end = null;
    }
    final small = text.bodySmall!.copyWith(color: PlayerColors.textSoft);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ShravyaSpace.screen),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: SizedBox(
              height: PlayerSize.progressThumb,
              child: LayoutBuilder(
                builder: (context, c) {
                  final x = c.maxWidth * fraction;
                  return Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.centerLeft,
                    children: [
                      Container(
                        height: PlayerSize.progressHeight,
                        decoration: BoxDecoration(
                          color: PlayerColors.line,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      Container(
                        width: x,
                        height: PlayerSize.progressHeight,
                        decoration: BoxDecoration(
                          color: PlayerColors.text,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      Positioned(
                        left: (x - PlayerSize.progressThumb / 2).clamp(
                          0.0,
                          c.maxWidth - PlayerSize.progressThumb,
                        ),
                        child: Container(
                          width: PlayerSize.progressThumb,
                          height: PlayerSize.progressThumb,
                          decoration: const BoxDecoration(
                            color: PlayerColors.text,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: ShravyaSpace.s),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: ShravyaSpace.l,
            children: [
              Text(l10n.playerPage(at.page), style: small),
              if (end != null) Text(end, style: small),
            ],
          ),
        ],
      ),
    );
  }
}

class _Controls extends ConsumerWidget {
  const _Controls();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final s = ref.watch(readingProvider);
    final buttons =
        ref.watch(playerButtonsProvider).value ?? const PlayerButtons();
    final actions = ref.read(playerActionsProvider.notifier);
    final reading = ref.read(readingProvider.notifier);
    final placed = s.position != null;
    final resume =
        s.status == ReadingStatus.paused ||
        (s.status == ReadingStatus.failed && s.position != null);
    final mainLabel = s.active
        ? l10n.readingPauseLabel
        : resume
        ? l10n.readingResumeLabel
        : l10n.readingPlay;

    Widget skip(Jump jump, String label, bool forward) => Semantics(
      container: true,
      button: true,
      enabled: placed,
      label: label,
      excludeSemantics: true,
      onTap: placed ? () => actions.tap(jump) : null,
      child: SizedBox(
        width: PlayerSize.sideButton,
        height: PlayerSize.sideButton,
        child: InkResponse(
          onTap: placed ? () => actions.tap(jump) : null,
          child: Opacity(
            opacity: placed ? 1 : 0.4,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Transform.flip(
                  flipX: forward,
                  child: const Icon(
                    Icons.replay,
                    size: PlayerSize.controlIcon,
                    color: PlayerColors.text,
                  ),
                ),
                Text(
                  '$skipSeconds',
                  textScaler: TextScaler.noScaling,
                  style: shravyaStyle(
                    family: ShravyaFonts.body,
                    size: 10,
                    weight: 600,
                    color: PlayerColors.text,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    Widget section(Jump jump, IconData icon, String label, bool on) =>
        IconButton(
          tooltip: label,
          iconSize: PlayerSize.controlIcon,
          color: PlayerColors.text,
          disabledColor: PlayerColors.line,
          constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
          onPressed: on ? () => actions.tap(jump) : null,
          icon: Icon(icon),
        );

    void main() {
      if (s.active) {
        unawaited(reading.pause());
      } else {
        unawaited(reading.play());
      }
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ShravyaSpace.l,
        ShravyaSpace.l,
        ShravyaSpace.l,
        0,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          section(
            Jump.previousSection,
            Icons.skip_previous,
            l10n.playerPreviousSection,
            buttons.previousSection,
          ),
          skip(Jump.back, l10n.playerBack(skipSeconds), false),
          Semantics(
            container: true,
            button: true,
            label: mainLabel,
            excludeSemantics: true,
            onTap: main,
            child: SizedBox(
              width: PlayerSize.playButton,
              height: PlayerSize.playButton,
              child: Material(
                color: PlayerColors.text,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: main,
                  child: Icon(
                    s.active ? Icons.pause : Icons.play_arrow,
                    size: PlayerSize.playIcon,
                    color: PlayerColors.background,
                  ),
                ),
              ),
            ),
          ),
          skip(Jump.forward, l10n.playerForward(skipSeconds), true),
          section(
            Jump.nextSection,
            Icons.skip_next,
            l10n.playerNextSection,
            buttons.nextSection,
          ),
        ],
      ),
    );
  }
}

class _Options extends ConsumerWidget {
  const _Options({required this.map});

  final Manifest map;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final speed = ref.watch(speedProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ShravyaSpace.screen,
        ShravyaSpace.l,
        ShravyaSpace.screen,
        0,
      ),
      // Side by side, as the mockup; on two lines with large text.
      child: Wrap(
        spacing: ShravyaSpace.s,
        runSpacing: ShravyaSpace.m,
        children: [
          Theme(
            data: Theme.of(context).copyWith(
              outlinedButtonTheme: OutlinedButtonThemeData(
                style: OutlinedButton.styleFrom(
                  foregroundColor: PlayerColors.text,
                  side: const BorderSide(color: PlayerColors.line),
                ),
              ),
            ),
            child: SpeedMenu(speed: speed, outlined: true),
          ),
          SleepButton(hasSections: map.sections.isNotEmpty),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: PlayerColors.accent,
              foregroundColor: PlayerColors.text,
              minimumSize: const Size(96, PlayerSize.optionHeight),
              padding: const EdgeInsets.symmetric(horizontal: ShravyaSpace.m),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(ShravyaRadii.small),
              ),
            ),
            onPressed: () => showGoToSheet(context, map),
            icon: const Icon(Icons.list),
            label: Text(l10n.goToButton),
          ),
        ],
      ),
    );
  }
}

class _Note extends ConsumerWidget {
  const _Note({required this.map});

  final Manifest map;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final note = noteLine(l10n, map, ref.watch(readingProvider));
    if (note == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ShravyaSpace.screen,
        ShravyaSpace.m,
        ShravyaSpace.screen,
        0,
      ),
      child: Semantics(
        liveRegion: true,
        child: Text(
          note,
          style: Theme.of(context).textTheme.bodyLarge!
              .copyWith(color: PlayerColors.text),
        ),
      ),
    );
  }
}
