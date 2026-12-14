// Settings, "Voice packs" (ST-29 spec 4.2): each downloaded pack, the
// space it takes, and Remove.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../widgets/tab_page.dart';
import '../theme/tokens.dart';
import '../voices/voice_state.dart';
import 'catalog.dart';
import 'pack_card.dart';
import 'pack_state.dart';

class VoicePacksSection extends ConsumerWidget {
  const VoicePacksSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final body = Theme.of(context).textTheme.bodyLarge!;
    // The list is read again after a download or a removal.
    ref.watch(voicesProvider);
    final store = ref.watch(packStoreProvider);
    final offered = {for (final v in ref.watch(naturalOfferProvider)) v.pack};
    final here = [
      for (final p in packs)
        if (offered.contains(p) && store.installed(p)) p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(l10n.voicePacksSection),
        const SizedBox(height: ShravyaSpace.m),
        if (here.isEmpty) Text(l10n.voicePacksNone, style: body),
        for (final p in here)
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.voicePackRow(packLanguages(p), megabytes(p.size)),
                  style: body,
                ),
              ),
              const SizedBox(width: ShravyaSpace.s),
              Semantics(
                container: true,
                button: true,
                label: l10n.voicePackRemoveHint(
                  packLanguages(p),
                  megabytes(p.size),
                ),
                excludeSemantics: true,
                onTap: () => ref.read(packDownloadsProvider.notifier).remove(p),
                child: TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(
                      ShravyaSize.minTouch,
                      ShravyaSize.minTouch,
                    ),
                  ),
                  onPressed: () =>
                      ref.read(packDownloadsProvider.notifier).remove(p),
                  child: Text(l10n.voicePackRemove),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
