// Home (ST-08 spec 4.2): the app name and the "Turn a document into audio"
// card, which starts an import (ST-09 spec 4.1); above it, the kept
// document's "Continue listening" card (ST-17).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../import/import_controller.dart';
import '../import/import_limits.dart';
import '../import/import_state.dart';
import '../preview/preview_controller.dart';
import '../router.dart';
import '../shell/tab_scroll.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/tab_page.dart';
import 'continue_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A picked file opens the import screen.
    ref.listen(importControllerProvider, (_, next) {
      if (next is ImportCopying) context.go(Routes.import);
    });
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final text = Theme.of(context).textTheme;

    final header = Semantics(
      header: true,
      label: l10n.appName,
      excludeSemantics: true,
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: ShravyaSpace.m,
        children: [
          Text(l10n.appName, style: text.headlineLarge),
          Padding(
            padding: const EdgeInsets.only(bottom: ShravyaSpace.xs),
            child: Text(
              l10n.appNameDevanagari,
              style: shravyaStyle(
                family: ShravyaFonts.devanagari,
                size: ShravyaText.devanagariBeside,
                weight: 400,
                color: colors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );

    return TabPage(
      tab: AppTab.home,
      children: [
        header,
        // The kept document (ST-17), above the import card.
        if (ref.watch(readyImportIdProvider) != null) const ContinueListening(),
        _HeroCard(
          onChoose: () =>
              ref.read(importControllerProvider.notifier).pickFile(),
          onPaste: () => context.go(Routes.paste),
        ),
      ],
    );
  }
}

/// The accent card from the Home mockup.
class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.onChoose, required this.onPaste});

  final VoidCallback onChoose;
  final VoidCallback onPaste;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final ring = colors.onAccent.withValues(alpha: 0.08);
    const mb = ImportLimits.maxBytes ~/ (1024 * 1024);
    // Large text: the buttons go one under the other.
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.3;

    final choose = FilledButton.icon(
      onPressed: onChoose,
      style: FilledButton.styleFrom(
        backgroundColor: colors.onAccent,
        foregroundColor: colors.onAccentButtonText,
        minimumSize: const Size.fromHeight(ShravyaSize.heroButtonHeight),
        padding: const EdgeInsets.symmetric(horizontal: ShravyaSpace.s),
        textStyle: withWeight(text.bodyLarge!, 600),
      ),
      icon: _Icon('assets/icons/upload.svg', colors.onAccentButtonText),
      label: Text(l10n.chooseFileButton, semanticsLabel: l10n.chooseFileLabel),
    );
    final paste = OutlinedButton.icon(
      onPressed: onPaste,
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.onAccent,
        side: BorderSide(
          color: colors.onAccentOutline,
          width: ShravyaSize.outlineWidth,
        ),
        minimumSize: const Size.fromHeight(ShravyaSize.heroButtonHeight),
        padding: const EdgeInsets.symmetric(horizontal: ShravyaSpace.s),
        textStyle: withWeight(text.bodyLarge!, 600),
      ),
      icon: _Icon('assets/icons/paste.svg', colors.onAccent),
      label: Text(l10n.pasteTextButton, semanticsLabel: l10n.pasteTextLabel),
    );

    return Semantics(
      container: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(ShravyaRadii.hero),
        child: ColoredBox(
          color: colors.accent,
          child: Stack(
            children: [
              // Decoration only, as in the mockup.
              Positioned(right: -36, top: -36, child: _Circle(150, ring)),
              Positioned(right: 4, top: 4, child: _Circle(92, ring)),
              Padding(
                padding: const EdgeInsets.all(ShravyaSpace.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.homeCardTitle,
                                style: text.headlineSmall!.copyWith(
                                  color: colors.onAccent,
                                ),
                              ),
                              const SizedBox(height: ShravyaSpace.s),
                              Text(
                                l10n.homeCardLine,
                                style: text.bodySmall!.copyWith(
                                  color: colors.onAccentSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: ShravyaSpace.m),
                        _WaveBars(colors.highlight),
                      ],
                    ),
                    const SizedBox(height: ShravyaSpace.l),
                    Semantics(
                      container: true,
                      label: l10n.homeFormatsLabel(mb),
                      excludeSemantics: true,
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _Chip(l10n.homeChipPdf),
                          _Chip(l10n.homeChipDocx),
                          _Chip(l10n.homeChipTxt),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: ShravyaSpace.xs,
                            ),
                            child: Text(
                              l10n.homeChipLimit(mb),
                              style: shravyaStyle(
                                family: ShravyaFonts.body,
                                size: ShravyaText.chip,
                                weight: 400,
                                color: colors.onAccentSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: ShravyaSpace.l),
                    if (stacked) ...[
                      choose,
                      const SizedBox(height: ShravyaSpace.s),
                      paste,
                    ] else
                      Row(
                        children: [
                          Expanded(flex: 14, child: choose),
                          const SizedBox(width: ShravyaSpace.s),
                          Expanded(flex: 10, child: paste),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      // No alignment here: with one, the chip would fill the whole row.
      constraints: const BoxConstraints(minHeight: ShravyaSize.chipHeight),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colors.onAccentChip,
        borderRadius: BorderRadius.circular(ShravyaRadii.round),
      ),
      child: Text(
        label,
        style: shravyaStyle(
          family: ShravyaFonts.body,
          size: ShravyaText.chip,
          weight: 600,
          color: colors.onAccent,
        ),
      ),
    );
  }
}

/// The audio bars of the mockup. Decoration only.
class _WaveBars extends StatelessWidget {
  const _WaveBars(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: const EdgeInsets.only(top: 6),
      child: SizedBox(
        height: 56,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, h) in ShravyaSize.waveBars.indexed) ...[
              if (i > 0) const SizedBox(width: ShravyaSize.waveBarGap),
              Container(
                width: ShravyaSize.waveBarWidth,
                height: h,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(
                    ShravyaSize.waveBarWidth / 2,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class _Icon extends StatelessWidget {
  const _Icon(this.asset, this.color);

  final String asset;
  final Color color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    asset,
    width: ShravyaSize.heroButtonIcon,
    height: ShravyaSize.heroButtonIcon,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
  );
}

class _Circle extends StatelessWidget {
  const _Circle(this.size, this.color);

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    ),
  );
}
