// The voice pack card (ST-29 spec 4.2): what a pack brings, its size, and
// its download: progress and Cancel, or what went wrong and Try again.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/language_names_en.dart';
import '../theme/tokens.dart';
import '../voices/voice_info.dart';
import 'catalog.dart';
import 'downloader.dart';
import 'pack_state.dart';

/// The languages a pack speaks, in words: "Bengali, Kannada, Tamil".
/// With [only], just those languages (a BCP 47 language code each).
String packLanguages(Pack pack, {Set<String>? only}) {
  final names = <String>{
    for (final v in naturalVoices)
      if (v.pack == pack &&
          (only == null || only.contains(languageOf(v.locale))))
        languageNames[languageOf(v.locale)] ?? v.locale,
  }.toList()..sort();
  return names.join(', ');
}

/// The download's state in words, or null when there's nothing to say.
String? packProblem(AppLocalizations l10n, Pack pack, PackDownload? d) =>
    switch (d?.problem) {
      null || DownloadProblem.cancelled => null,
      DownloadProblem.network => l10n.packErrorNetwork,
      DownloadProblem.space => l10n.packErrorSpace(
        megabytes(d!.need ?? pack.size + spareBytes),
      ),
      DownloadProblem.damaged => l10n.packErrorDamaged,
    };

class PackCard extends ConsumerWidget {
  const PackCard({required this.pack, this.languages, super.key});

  final Pack pack;

  /// The languages to name (language codes); null names all of the pack's.
  final Set<String>? languages;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    final d = ref.watch(packDownloadsProvider.select((m) => m[pack.id]));
    final downloads = ref.read(packDownloadsProvider.notifier);
    final size = megabytes(pack.size);
    final problem = packProblem(l10n, pack, d);
    final running = d?.running ?? false;
    final button = OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(ShravyaSize.minTouch),
    );

    return Container(
      padding: const EdgeInsets.all(ShravyaSpace.l),
      decoration: BoxDecoration(
        color: colors.card,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(ShravyaRadii.small),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.packOffer(packLanguages(pack, only: languages)),
            style: text.titleMedium,
          ),
          const SizedBox(height: ShravyaSpace.xs),
          Text(
            l10n.packOfferLine,
            style: text.bodyMedium!.copyWith(color: colors.textSecondary),
          ),
          Text(
            l10n.voicesBy(pack.credit),
            style: text.bodyMedium!.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: ShravyaSpace.m),
          if (running) ...[
            Semantics(
              container: true,
              label: l10n.packDownloading(megabytes(d!.done), size),
              child: ExcludeSemantics(
                child: LinearProgressIndicator(value: d.fraction),
              ),
            ),
            const SizedBox(height: ShravyaSpace.s),
            ExcludeSemantics(
              child: Text(
                l10n.packDownloading(megabytes(d.done), size),
                style: text.bodyMedium,
              ),
            ),
            const SizedBox(height: ShravyaSpace.s),
            Semantics(
              container: true,
              button: true,
              label: l10n.packCancelHint,
              excludeSemantics: true,
              onTap: () => downloads.cancel(pack),
              child: OutlinedButton(
                style: button,
                onPressed: () => downloads.cancel(pack),
                child: Text(l10n.packCancel),
              ),
            ),
          ] else ...[
            if (problem != null) ...[
              Semantics(
                liveRegion: true,
                child: Text(
                  problem,
                  style: text.bodyLarge!.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
              const SizedBox(height: ShravyaSpace.s),
            ],
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(ShravyaSize.minTouch),
              ),
              onPressed: () => downloads.start(pack),
              child: Text(
                problem == null ? l10n.packGet(size) : l10n.packTryAgain,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
