// The voice list (ST-12 spec 4.1, 4.2, plan 3.6): the language filter and
// the voice rows, with samples. Used by the Voices tab and by the
// preview's "Change" screen.
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../natural/catalog.dart';
import '../natural/pack_card.dart';
import '../natural/pack_state.dart';
import '../theme/tokens.dart';
import 'get_voices.dart';
import 'sample.dart';
import 'voice_info.dart';
import 'voice_state.dart';

/// The name the screens show for a voice: its readable name, or
/// "English (India) voice 2" for a code (plan 3.2).
String voiceLabel(AppLocalizations l10n, VoiceInfo v) {
  final name = v.readableName;
  if (name == null) return l10n.voicesNumbered(v.language, v.number);
  return v.number > 0 ? l10n.voicesNameNumbered(name, v.number) : name;
}

SampleTexts sampleTexts(AppLocalizations l10n) => SampleTexts(
  english: l10n.voicesSampleEnglish,
  hindi: l10n.voicesSampleHindi,
);

/// The language groups of a list, in the filter's order: [first] (when
/// there are voices for it), then the others by name.
List<String> languageGroups(List<VoiceInfo> voices, String? first) {
  final names = {for (final v in voices) v.language}.toList()..sort();
  if (first != null && names.remove(first)) names.insert(0, first);
  return names;
}

/// Which group the filter starts on (spec 4.1, 5): the group of [preferred]
/// (the phone's language, or the document's); for a tag without a region,
/// the group with the phone's region, then any group of that language; or
/// null, which is "All languages".
String? startGroup(List<VoiceInfo> voices, String preferred, String phone) {
  final groups = {for (final v in voices) v.language};
  final exact = languageWords(preferred);
  if (groups.contains(exact)) return exact;
  final language = languageOf(preferred);
  final region = regionOf(phone);
  final same = voices.where((v) => v.languageCode == language).toList();
  for (final v in same) {
    if (regionOf(v.locale) == region) return v.language;
  }
  return same.isEmpty ? null : same.first.language;
}

/// Voices of a group (or all), in the order the list shows them.
List<VoiceInfo> voicesIn(
  List<VoiceInfo> voices,
  String? group,
  AppLocalizations l10n,
) {
  final list = [
    for (final v in voices)
      if (group == null || v.language == group) v,
  ];
  list.sort((a, b) {
    final byLanguage = a.language.compareTo(b.language);
    if (byLanguage != 0) return byLanguage;
    // Natural voices first (ST-29 spec 4.1), downloaded ones before those
    // still to get, then the catalog's order.
    if (a.natural != b.natural) return a.natural ? -1 : 1;
    if (a.natural) {
      if (a.installed != b.installed) return a.installed ? -1 : 1;
      return naturalVoices
          .indexOf(a.raw.natural!)
          .compareTo(naturalVoices.indexOf(b.raw.natural!));
    }
    final aCode = a.readableName == null, bCode = b.readableName == null;
    if (aCode != bCode) return aCode ? 1 : -1; // Names first, then codes.
    if (aCode) return a.number.compareTo(b.number);
    return voiceLabel(l10n, a).compareTo(voiceLabel(l10n, b));
  });
  return list;
}

/// A scrolling voice list with a filter: [header] on top, then the
/// filter, then the rows. [onChoose] is called with a tapped voice.
class VoicePicker extends ConsumerStatefulWidget {
  const VoicePicker({
    required this.header,
    required this.preferredLanguage,
    required this.onChoose,
    this.marked,
    this.markLabel,
    this.controller,
    super.key,
  });

  final List<Widget> header;

  /// The filter starts on this language (a BCP 47 tag).
  final String preferredLanguage;

  final void Function(VoiceInfo voice, String label) onChoose;

  /// The voice to mark ("Default" or "This document"), and its tag.
  final VoiceInfo? marked;
  final String? markLabel;

  final ScrollController? controller;

  @override
  ConsumerState<VoicePicker> createState() => _VoicePickerState();
}

class _VoicePickerState extends ConsumerState<VoicePicker> {
  /// The chosen group; null is "All languages".
  String? _group;

  /// The group the filter started on: it stays first, so chips don't move
  /// when one is chosen.
  String? _first;
  bool _decided = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(voicesProvider);
    final phone = ref.watch(phoneLocaleProvider);
    final slivers = <Widget>[
      SliverList.list(
        children: [
          for (final w in widget.header) ...[
            w,
            const SizedBox(height: ShravyaSpace.l),
          ],
        ],
      ),
    ];
    final list = async.value;
    if (list == null && async.isLoading) {
      slivers.add(SliverToBoxAdapter(child: _Line(l10n.voicesLoading)));
    } else if (list == null || list.voices.isEmpty) {
      slivers.add(const SliverToBoxAdapter(child: NoVoices()));
    } else {
      final voices = [...list.voices, ...list.toGet];
      if (!_decided) {
        _group = _first = startGroup(voices, widget.preferredLanguage, phone);
        _decided = true;
      }
      if (_group != null && !voices.any((v) => v.language == _group)) {
        _group = null; // Its voices are gone.
      }
      final groups = languageGroups(voices, _first);
      final shown = voicesIn(voices, _group, l10n);
      // A card for each pack with voices to get in this view (spec 4.2).
      final offers = <Pack, Set<String>>{};
      for (final v in shown.where((v) => !v.installed)) {
        offers.putIfAbsent(v.raw.natural!.pack, () => {}).add(v.languageCode);
      }
      slivers
        ..add(
          SliverToBoxAdapter(
            child: _Filter(
              groups: groups,
              counts: {
                for (final g in groups)
                  g: voices.where((v) => v.language == g).length,
              },
              chosen: _group,
              onChoose: (g) => setState(() => _group = g),
            ),
          ),
        )
        ..add(const SliverToBoxAdapter(child: SizedBox(height: ShravyaSpace.s)))
        ..add(
          SliverList.list(
            children: [
              for (final MapEntry(key: pack, value: languages)
                  in offers.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: ShravyaSpace.m),
                  child: PackCard(
                    pack: pack,
                    languages: _group == null ? null : languages,
                  ),
                ),
            ],
          ),
        )
        ..add(
          SliverList.builder(
            itemCount: shown.length,
            itemBuilder: (context, i) {
              final v = shown[i];
              final marked = widget.marked?.same(v.raw) ?? false;
              return VoiceRow(
                voice: v,
                mark: marked ? widget.markLabel : null,
                onChoose: v.installed
                    ? () => widget.onChoose(v, voiceLabel(l10n, v))
                    : () => ref
                          .read(packDownloadsProvider.notifier)
                          .start(v.raw.natural!.pack),
              );
            },
          ),
        )
        ..add(
          const SliverPadding(
            padding: EdgeInsets.only(top: ShravyaSpace.l),
            sliver: SliverToBoxAdapter(child: MoreVoices()),
          ),
        );
    }
    return CustomScrollView(
      controller: widget.controller,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            ShravyaSpace.screen,
            ShravyaSpace.l,
            ShravyaSpace.screen,
            ShravyaSpace.screen,
          ),
          sliver: SliverMainAxisGroup(slivers: slivers),
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
  );
}

/// "Don't see your language?" and "Get more voices", below the voice rows
/// (ST-26 spec 4.1, 4.2). On iPhone, directions instead of a button.
class MoreVoices extends ConsumerWidget {
  const MoreVoices({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final style = Theme.of(context).textTheme.bodyLarge;
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return Text(l10n.voicesMoreIos, style: style);
    }
    void open() => ref.read(getVoicesProvider)();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.voicesMoreQuestion, style: style),
        const SizedBox(height: ShravyaSpace.s),
        Semantics(
          label: l10n.voicesGetMoreHint,
          button: true,
          excludeSemantics: true,
          onTap: open,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(ShravyaSize.minTouch),
            ),
            onPressed: open,
            child: Text(l10n.voicesGetMore),
          ),
        ),
      ],
    );
  }
}

/// "No voices were found on this phone.", with a way to add some (spec
/// 4.6).
class NoVoices extends ConsumerWidget {
  const NoVoices({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Line(l10n.voicesNone),
        const SizedBox(height: ShravyaSpace.m),
        if (ios)
          Text(
            l10n.voicesIosDirections,
            style: Theme.of(context).textTheme.bodyLarge,
          )
        else
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(ShravyaSize.minTouch),
            ),
            onPressed: () => ref.read(getVoicesProvider)(),
            child: Text(l10n.voicesGetAny),
          ),
      ],
    );
  }
}

class _Filter extends StatelessWidget {
  const _Filter({
    required this.groups,
    required this.counts,
    required this.chosen,
    required this.onChoose,
  });

  final List<String> groups;
  final Map<String, int> counts;
  final String? chosen;
  final ValueChanged<String?> onChoose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    Widget chip(String label, bool selected, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.only(right: ShravyaSpace.s),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) => onTap(),
        materialTapTargetSize: MaterialTapTargetSize.padded,
        labelStyle: Theme.of(context).textTheme.labelLarge!
            .copyWith(color: colors.text),
        selectedColor: colors.chip,
        backgroundColor: colors.card,
        side: BorderSide(
          color: selected ? colors.selectedOutline : colors.border,
        ),
      ),
    );
    return SizedBox(
      height: ShravyaSize.minTouch + ShravyaSpace.s,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          chip(l10n.voicesAllLanguages, chosen == null, () => onChoose(null)),
          for (final g in groups)
            chip(
              l10n.voicesLanguageCount(g, counts[g] ?? 0),
              chosen == g,
              () => onChoose(g),
            ),
        ],
      ),
    );
  }
}

/// One voice: name, language, tags, and a play or stop button (spec 4.1,
/// 4.2). Tapping the row chooses the voice.
class VoiceRow extends ConsumerWidget {
  const VoiceRow({
    required this.voice,
    required this.onChoose,
    this.mark,
    super.key,
  });

  final VoiceInfo voice;
  final VoidCallback onChoose;

  /// "Default" or "This document", when this voice is the marked one.
  final String? mark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    final label = voiceLabel(l10n, voice);
    final status = ref.watch(sampleProvider.select((s) => s.of(voice)));
    final playing =
        status == SampleStatus.starting || status == SampleStatus.speaking;
    final natural = voice.raw.natural;
    final tags = [
      ?mark,
      if (natural != null) ...[
        l10n.voicesNatural,
        natural.female ? l10n.voicesFemale : l10n.voicesMale,
        if (!voice.installed) l10n.voicesPackNeeded,
      ],
      switch (voice.quality) {
        VoiceQuality.high => l10n.voicesHighQuality,
        VoiceQuality.standard => l10n.voicesStandardQuality,
        null => null,
      },
      if (voice.needsInternet) l10n.voicesNeedsInternet,
    ].nonNulls.toList();
    final error = switch (status) {
      SampleStatus.failed => l10n.voicesSampleFailed,
      SampleStatus.networkFailed => l10n.voicesSampleNetwork,
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                container: true,
                button: true,
                selected: mark != null,
                label: voice.installed
                    ? [
                        label,
                        voice.language,
                        ...tags,
                        if (natural != null) l10n.voicesBy(natural.pack.credit),
                      ].join(', ')
                    : l10n.packGetVoiceHint(
                        label,
                        voice.language,
                        megabytes(natural!.pack.size),
                      ),
                excludeSemantics: true,
                onTap: onChoose,
                child: InkWell(
                  onTap: onChoose,
                  borderRadius: BorderRadius.circular(ShravyaRadii.small),
                  child: Container(
                    constraints: const BoxConstraints(
                      minHeight: ShravyaSize.minTouch + ShravyaSpace.l,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: ShravyaSpace.s,
                      vertical: ShravyaSpace.s,
                    ),
                    decoration: mark != null
                        ? BoxDecoration(
                            color: colors.chip,
                            borderRadius: BorderRadius.circular(
                              ShravyaRadii.small,
                            ),
                          )
                        : null,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          label,
                          style: text.bodyLarge!.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          [voice.language, ...tags].join(' · '),
                          style: text.bodyMedium!.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                        if (natural != null)
                          Text(
                            l10n.voicesBy(natural.pack.credit),
                            style: text.bodySmall!.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: ShravyaSpace.s),
            if (!voice.installed)
              IconButton(
                tooltip: l10n.packGet(megabytes(natural!.pack.size)),
                iconSize: 28,
                color: colors.accentText,
                constraints: const BoxConstraints(
                  minWidth: ShravyaSize.minTouch,
                  minHeight: ShravyaSize.minTouch,
                ),
                onPressed: () => ref
                    .read(packDownloadsProvider.notifier)
                    .start(natural.pack),
                icon: const Icon(Icons.download_outlined),
              )
            else
              IconButton(
                tooltip: playing
                    ? l10n.voicesStop(label)
                    : l10n.voicesHear(label),
                iconSize: 28,
                color: colors.accentText,
                constraints: const BoxConstraints(
                  minWidth: ShravyaSize.minTouch,
                  minHeight: ShravyaSize.minTouch,
                ),
                onPressed: () => ref
                    .read(sampleProvider.notifier)
                    .play(voice, sampleTexts(l10n)),
                icon: Icon(
                  playing
                      ? Icons.stop_circle_outlined
                      : Icons.play_circle_outline,
                ),
              ),
          ],
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ShravyaSpace.s,
              0,
              ShravyaSpace.s,
              ShravyaSpace.s,
            ),
            child: Semantics(
              liveRegion: true,
              child: Text(
                error,
                style: text.bodyLarge!.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
