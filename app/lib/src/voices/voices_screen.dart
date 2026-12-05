// The Voices tab (ST-12 spec 4.1 to 4.3, 4.6): the phone's voices, samples,
// and the default voice.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../shell/tab_scroll.dart';
import '../theme/tokens.dart';
import '../widgets/tab_page.dart';
import 'saved_voice.dart';
import 'voice_list.dart';
import 'voice_state.dart';

class VoicesScreen extends ConsumerWidget {
  const VoicesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final controller = ref.watch(tabScrollControllersProvider)[AppTab.voices]!;
    final phone = ref.watch(phoneLocaleProvider);
    final saved = ref.watch(defaultVoiceProvider);
    final list = ref.watch(voicesProvider).value;
    final marked = list == null ? null : saved?.findIn(list.voices);
    final missing = list == null || list.voices.isEmpty
        ? null
        : missingDefault(list: list, defaultVoice: saved, phoneLocale: phone);
    return SafeArea(
      bottom: false,
      child: VoicePicker(
        controller: controller,
        preferredLanguage: phone,
        marked: marked,
        markLabel: l10n.voicesDefaultTag,
        header: [
          ScreenTitle(l10n.voicesTitle),
          if (missing != null)
            MissingVoiceNote(
              text: l10n.voicesMissing(
                missing.saved.name,
                missing.instead == null
                    ? missing.saved.name
                    : voiceLabel(l10n, missing.instead!),
              ),
            ),
        ],
        onChoose: (voice, label) {
          ref
              .read(defaultVoiceProvider.notifier)
              .choose(SavedVoice.of(voice, label));
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(content: Text(l10n.voicesNowDefault(label))),
            );
        },
      ),
    );
  }
}

/// "Aditi is no longer on this phone…" (spec 4.6), with an optional
/// action.
class MissingVoiceNote extends StatelessWidget {
  const MissingVoiceNote({required this.text, this.action, super.key});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ShravyaRadii.medium),
        side: BorderSide(color: colors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(ShravyaSpace.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
            ),
            if (action != null) ...[
              const SizedBox(height: ShravyaSpace.s),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
