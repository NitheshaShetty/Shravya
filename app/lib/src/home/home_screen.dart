// Home (spec 4.2): the app name and a placeholder for the "Turn a document
// into audio" card. ST-09 makes the card work.
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../shell/tab_scroll.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/tab_page.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
        _HeroCard(title: l10n.homeCardTitle, line: l10n.homeCardLine),
      ],
    );
  }
}

/// The accent card from the Home mockup, without its buttons for now.
class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.title, required this.line});

  final String title;
  final String line;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final ring = colors.onAccent.withValues(alpha: 0.08);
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: text.headlineSmall!.copyWith(
                        color: colors.onAccent,
                      ),
                    ),
                    const SizedBox(height: ShravyaSpace.s),
                    Text(
                      line,
                      style: text.bodySmall!.copyWith(
                        color: colors.onAccentSecondary,
                      ),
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
