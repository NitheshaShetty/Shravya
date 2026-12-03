// The 3 theme options side by side, each with a small picture of the look,
// as in the Settings mockup (spec 4.4, plan 4.6).
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import '../theme/theme_choice.dart';
import '../theme/tokens.dart';

class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key, required this.value, required this.onChanged});

  final ThemeChoice value;
  final ValueChanged<ThemeChoice> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final labels = {
      ThemeChoice.light: l10n.themeLight,
      ThemeChoice.dark: l10n.themeDark,
      ThemeChoice.system: l10n.themeSystem,
    };
    return Semantics(
      label: l10n.themeGroupLabel,
      container: true,
      explicitChildNodes: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, choice) in labels.keys.indexed) ...[
            if (i > 0) const SizedBox(width: ShravyaSpace.m - 2),
            Expanded(
              child: _Option(
                choice: choice,
                label: labels[choice]!,
                selected: choice == value,
                onTap: () => onChanged(choice),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.choice,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final ThemeChoice choice;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(ShravyaRadii.medium);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: colors.card,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: selected
              ? BorderSide(color: colors.selectedOutline, width: 2)
              : BorderSide(color: colors.border),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: ShravyaSpace.m,
              horizontal: ShravyaSpace.xs + 2,
            ),
            child: Column(
              children: [
                _Preview(choice: choice),
                const SizedBox(height: ShravyaSpace.m - 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _Radio(selected: selected),
                    const SizedBox(width: ShravyaSpace.s - 2),
                    Flexible(
                      child: Text(
                        label,
                        style: withWeight(
                          Theme.of(context).textTheme.labelLarge!,
                          600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The radio ring: thick in the selected colour when chosen.
class _Radio extends StatelessWidget {
  const _Radio({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: selected
            ? Border.all(color: colors.selectedOutline, width: 5)
            : Border.all(color: colors.textSecondary, width: 2),
      ),
    );
  }
}

/// A small phone picture: light, dark, or half and half for System.
class _Preview extends StatelessWidget {
  const _Preview({required this.choice});

  final ThemeChoice choice;

  @override
  Widget build(BuildContext context) {
    const light = ShravyaColors.light;
    const dark = ShravyaColors.dark;
    final (left, right) = switch (choice) {
      ThemeChoice.light => (light, light),
      ThemeChoice.dark => (dark, dark),
      ThemeChoice.system => (light, dark),
    };
    return Container(
      width: ShravyaSize.themePreviewWidth,
      height: ShravyaSize.themePreviewHeight,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(ShravyaRadii.small),
        border: Border.all(color: context.colors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [_half(left), _half(right)],
      ),
    );
  }

  Widget _half(ShravyaColors c) {
    // Heights and corners as in the Settings mockup.
    Widget bar(
      double height,
      double radius, {
      double widthFactor = 1,
      Color? color,
    }) => FractionallySizedBox(
      widthFactor: widthFactor,
      alignment: Alignment.centerLeft,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: color ?? c.previewBar,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
    return Expanded(
      child: ColoredBox(
        color: c.background,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              bar(6, 3),
              const SizedBox(height: 5),
              bar(14, 4, color: c.accent),
              const SizedBox(height: 5),
              bar(4, 2, widthFactor: 0.7),
            ],
          ),
        ),
      ),
    );
  }
}
