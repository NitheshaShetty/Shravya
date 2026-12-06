// One document on the Library tab (ST-18 plan 3.5, spec 4.3.4), as the
// `Library` mockup: the type badge, the title, "Open", the star, the place
// and voice, the progress bar, the status and the date added. The card is
// one screen-reader item; More is its own.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../import/import_format.dart';
import '../import/import_state.dart';
import '../import/quick_check.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../voices/voice_info.dart';
import '../voices/voice_list.dart';
import '../voices/voice_state.dart';
import 'library.dart';
import 'library_lines.dart';
import 'library_store.dart';

class LibraryItemCard extends ConsumerWidget {
  const LibraryItemCard({
    super.key,
    required this.item,
    required this.open,
    required this.onTap,
    this.onMore,
  });

  final LibraryItem item;

  /// The open document: Home and the player show it.
  final bool open;
  final VoidCallback onTap;

  /// The item menu (plan 3.6); no More button when null.
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final facts =
        ref.watch(libraryFactsProvider(item.id)).value ?? const LibraryFacts();
    final lines = libraryLines(l10n, item, facts);
    final voice = _voice(ref, facts);
    final voiceName = voice == null ? null : voiceLabel(l10n, voice);
    final now = ref.watch(libraryClockProvider)();
    final type = item.ready.info.type;
    final place = voiceName == null
        ? lines.place
        : l10n.libraryWithVoice(lines.place, voiceName);

    final label = [
      item.title,
      if (type != null) typeLabel(l10n, type),
      lines.place,
      if (voiceName != null) l10n.libraryVoiceSpoken(voiceName),
      lines.status,
      addedLine(l10n, item.info.added, now, spoken: true),
      if (item.info.favourite) l10n.libraryFavouriteSpoken,
      if (open) l10n.libraryOpenSpoken,
    ].join(', ');

    final small = text.bodySmall!;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            TypeBadge(type),
            const SizedBox(width: ShravyaSpace.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: item.title),
                        if (open) ...[
                          const TextSpan(text: '  '),
                          WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: _OpenLabel(l10n.libraryOpen),
                          ),
                        ],
                      ],
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: withWeight(text.bodyLarge!, 600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    place,
                    style: small.copyWith(color: colors.textSecondary),
                  ),
                ],
              ),
            ),
            if (item.info.favourite) ...[
              const SizedBox(width: ShravyaSpace.s),
              Icon(
                Icons.star_rounded,
                size: LibrarySize.star,
                color: colors.highlight,
              ),
            ],
          ],
        ),
        const SizedBox(height: LibrarySize.itemGap),
        ClipRRect(
          borderRadius: BorderRadius.circular(LibrarySize.bar / 2),
          child: LinearProgressIndicator(
            value: lines.progress,
            minHeight: LibrarySize.bar,
            color: lines.finished ? colors.done : colors.selectedOutline,
            backgroundColor: colors.border,
          ),
        ),
        const SizedBox(height: LibrarySize.itemGap),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: ShravyaSpace.m,
          runSpacing: ShravyaSpace.xs,
          children: [
            Text(
              lines.status,
              style: withWeight(small, 500).copyWith(
                color: lines.finished ? colors.done : colors.textSecondary,
              ),
            ),
            Text(
              addedLine(l10n, item.info.added, now),
              style: small.copyWith(color: colors.textSecondary),
            ),
          ],
        ),
      ],
    );

    return LibraryCardFrame(
      onTap: onTap,
      onLongPress: onMore,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Semantics(
              container: true,
              button: true,
              label: label,
              hint: l10n.libraryCardHint,
              onTap: onTap,
              onLongPress: onMore,
              excludeSemantics: true,
              child: content,
            ),
          ),
          if (onMore case final more?)
            Padding(
              padding: const EdgeInsets.only(left: ShravyaSpace.xs),
              child: SizedBox.square(
                dimension: ShravyaSize.minTouch,
                child: IconButton(
                  onPressed: more,
                  tooltip: l10n.libraryMore(item.title),
                  icon: Icon(Icons.more_vert, color: colors.textSecondary),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// The item's own voice, else the one ST-12 would choose for its
  /// language; null until the voice list is loaded.
  VoiceInfo? _voice(WidgetRef ref, LibraryFacts facts) {
    final list = ref.watch(voicesProvider).value;
    if (list == null) return null;
    return documentVoice(
      list: list,
      language: item.info.language,
      own: open ? ref.watch(ownVoiceProvider).value : facts.voice,
      defaultVoice: ref.watch(defaultVoiceProvider),
      phoneLocale: ref.watch(phoneLocaleProvider),
    ).voice;
  }
}

/// The import being read now (plan 3.3): the Processing row.
class ProcessingCard extends StatelessWidget {
  const ProcessingCard({super.key, required this.import, required this.onTap});

  final ImportReading import;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final status = import.pageCount > 0
        ? l10n.libraryReadingPage(import.page, import.pageCount)
        : l10n.libraryReading;
    return Semantics(
      container: true,
      button: true,
      label: l10n.libraryReadingLabel(import.info.name, status),
      onTap: onTap,
      excludeSemantics: true,
      child: LibraryCardFrame(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                TypeBadge(import.info.type),
                const SizedBox(width: ShravyaSpace.m),
                Expanded(
                  child: Text(
                    import.info.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: withWeight(text.bodyLarge!, 600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: ShravyaSpace.m),
            ClipRRect(
              borderRadius: BorderRadius.circular(LibrarySize.bar / 2),
              child: LinearProgressIndicator(
                value: import.pageCount > 0
                    ? import.page / import.pageCount
                    : null,
                minHeight: LibrarySize.bar,
                color: colors.highlight,
                backgroundColor: colors.border,
              ),
            ),
            const SizedBox(height: ShravyaSpace.m),
            Text(status, style: text.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// The card shape every Library row shares.
class LibraryCardFrame extends StatelessWidget {
  const LibraryCardFrame({
    super.key,
    required this.onTap,
    this.onLongPress,
    required this.child,
  });

  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(ShravyaRadii.medium);
    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: colors.border),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        onLongPress: onLongPress,
        // The card's own Semantics says what it is and does.
        excludeFromSemantics: true,
        child: Padding(
          padding: const EdgeInsets.all(LibrarySize.cardPadding),
          child: child,
        ),
      ),
    );
  }
}

/// "PDF", "DOCX" or "TXT" in a rounded square.
class TypeBadge extends StatelessWidget {
  const TypeBadge(this.type, {super.key});

  final DocType? type;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final t = type;
    return Container(
      width: LibrarySize.badge,
      height: LibrarySize.badge,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.border,
        borderRadius: BorderRadius.circular(ShravyaRadii.small),
      ),
      child: t == null
          ? null
          : Text(
              typeBadge(AppLocalizations.of(context), t),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              textScaler: TextScaler.noScaling,
              style: withWeight(
                Theme.of(context).textTheme.labelSmall!,
                600,
              ).copyWith(color: colors.textSecondary),
            ),
    );
  }
}

class _OpenLabel extends StatelessWidget {
  const _OpenLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: ShravyaSpace.s,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: colors.chip,
        borderRadius: BorderRadius.circular(ShravyaRadii.round),
      ),
      child: Text(
        text,
        style: withWeight(
          Theme.of(context).textTheme.labelSmall!,
          600,
        ).copyWith(color: colors.accentText),
      ),
    );
  }
}

/// Sizes from the `Library` mockup.
abstract final class LibrarySize {
  static const double badge = 44;
  static const double star = 20;
  static const double bar = 4;
  static const double cardPadding = 14;
  static const double chipHeight = 36;
  static const double searchHeight = 48;
  static const double itemGap = 10;
}
