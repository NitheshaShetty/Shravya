// Settings (spec 4.2, 4.4, Q3): Appearance, Privacy (ST-25) and the app
// version.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../app_info.dart';
import '../natural/pack_state.dart';
import '../natural/voice_packs_section.dart';
import '../router.dart';
import '../shell/tab_scroll.dart';
import '../theme/app_theme.dart';
import '../theme/theme_choice.dart';
import '../theme/tokens.dart';
import '../widgets/tab_page.dart';
import 'theme_picker.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final choice = ref.watch(themeChoiceProvider);
    final version = ref.watch(appVersionProvider);
    final phoneDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;

    final hint = switch (choice) {
      ThemeChoice.system =>
        phoneDark ? l10n.themeHintSystemDark : l10n.themeHintSystemLight,
      ThemeChoice.light => l10n.themeHintLight,
      ThemeChoice.dark => l10n.themeHintDark,
    };
    final small = Theme.of(context).textTheme.bodySmall;

    return TabPage(
      tab: AppTab.settings,
      children: [
        ScreenTitle(l10n.settingsTitle),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionLabel(l10n.appearanceSection),
            const SizedBox(height: ShravyaSpace.m),
            ThemePicker(
              value: choice,
              onChanged: (c) =>
                  ref.read(themeChoiceProvider.notifier).choose(c),
            ),
            const SizedBox(height: ShravyaSpace.m),
            Semantics(liveRegion: true, child: Text(hint, style: small)),
          ],
        ),
        // ST-29 spec 4.2: downloaded voice packs, when natural voices are
        // offered.
        if (ref.watch(naturalOfferProvider).isNotEmpty)
          const VoicePacksSection(),
        // ST-25 spec 4.1: documents stay on the phone, and the policy.
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionLabel(l10n.privacySection),
            const SizedBox(height: ShravyaSpace.m),
            Text(
              l10n.privacyLine,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: ShravyaSpace.s),
            Semantics(
              container: true,
              button: true,
              label: l10n.privacyPolicyRowHint,
              excludeSemantics: true,
              onTap: () => context.push(Routes.privacyPolicy),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                minTileHeight: ShravyaSize.minTouch,
                title: Text(
                  l10n.privacyPolicyRow,
                  style: Theme.of(context).textTheme.bodyLarge!
                      .copyWith(color: context.colors.accentText),
                ),
                trailing: Icon(
                  Icons.chevron_right,
                  color: context.colors.accentText,
                ),
                onTap: () => context.push(Routes.privacyPolicy),
              ),
            ),
          ],
        ),
        // Weight 500: the thin digits at 13 read better a little heavier.
        Text(
          l10n.versionLine(version.version, version.build),
          style: withWeight(small!, 500),
        ),
      ],
    );
  }
}
