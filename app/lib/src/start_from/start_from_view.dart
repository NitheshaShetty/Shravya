// The "Start from" card on the preview (ST-11 spec 4.1 to 4.5, plan 3.5):
// Section and Page tabs, the stop option and the button.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart' show GoRouterHelper;
import 'package:material_ui/material_ui.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../../l10n/app_localizations.dart';
import '../router.dart';
import '../theme/tokens.dart';
import 'page_input.dart';
import 'section_facts.dart';
import 'start_from_card.dart';

/// "3. Pricing" → "Pricing", for the button (the mockup drops the number).
String shortTitle(String title) {
  final t = title.replaceFirst(RegExp(r'^\d+(\.\d+)*\.?\s+'), '').trim();
  return t.isEmpty ? title.trim() : t;
}

/// "Page 1 to 120", "Page 1 to 34 (approx.)", "Virtual page 1 to 12".
String pageRange(AppLocalizations l, Manifest map) => switch (map.pageKind) {
  PageKind.pdf => l.startFromRangePdf(map.totals.pages),
  PageKind.approximate => l.startFromRangeApprox(map.totals.pages),
  PageKind.virtual => l.startFromRangeVirtual(map.totals.pages),
};

/// "PDF page 42 (printed 30)", "Page 12 (approx.)", "Virtual page 12".
String hintPage(AppLocalizations l, Manifest map, int page) {
  switch (map.pageKind) {
    case PageKind.approximate:
      return l.previewPageApprox(page);
    case PageKind.virtual:
      return l.previewPageVirtual(page);
    case PageKind.pdf:
      final printed = page <= map.pages.length
          ? map.pages[page - 1].label
          : null;
      return printed == null || printed == '$page'
          ? l.startFromPdfPage(page)
          : l.startFromPdfPagePrinted(page, printed);
  }
}

/// "Page 5 has no text to read. Starts at page 6." or null.
String? skippedLine(AppLocalizations l, ResolvedScope r) {
  final skipped = r.skippedPages;
  if (skipped.isEmpty) return null;
  return skipped.length == 1
      ? l.startFromSkippedPage(skipped.first, r.start.page)
      : l.startFromSkippedPages(skipped.first, skipped.last, r.start.page);
}

class StartFromView extends ConsumerStatefulWidget {
  const StartFromView({required this.map, super.key});

  final Manifest map;

  @override
  ConsumerState<StartFromView> createState() => _StartFromViewState();
}

class _StartFromViewState extends ConsumerState<StartFromView> {
  final _start = TextEditingController();
  final _end = TextEditingController();

  @override
  void dispose() {
    _start.dispose();
    _end.dispose();
    super.dispose();
  }

  /// Keeps a field showing [text] when the card changed it (a new import,
  /// or the end page following the start page).
  void _sync(TextEditingController c, String text) {
    if (c.text != text) {
      c.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    final map = widget.map;
    final state = ref.watch(startFromCardProvider);
    final card = ref.read(startFromCardProvider.notifier);
    _sync(_start, state.start);
    _sync(_end, state.end);
    final hasSections = map.sections.isNotEmpty;
    final onSection = hasSections && state.tab == CardTab.section;

    // Its own Material, so the rows' ink shows on the card.
    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ShravyaRadii.medium),
        side: BorderSide(color: colors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(ShravyaSpace.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(l10n.startFromTitle, style: text.titleMedium),
            ),
            const SizedBox(height: ShravyaSpace.m),
            if (hasSections)
              SegmentedButton<CardTab>(
                showSelectedIcon: false,
                style: ButtonStyle(
                  // The main text colour on both tabs; the chosen tab has
                  // the chip background, so both themes keep contrast.
                  foregroundColor: WidgetStatePropertyAll(colors.text),
                  backgroundColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? colors.chip
                        : colors.card,
                  ),
                  side: WidgetStatePropertyAll(
                    BorderSide(color: colors.border),
                  ),
                  minimumSize: const WidgetStatePropertyAll(
                    Size(0, ShravyaSize.minTouch),
                  ),
                ),
                segments: [
                  ButtonSegment(
                    value: CardTab.section,
                    label: Text(l10n.startFromSectionTab),
                  ),
                  ButtonSegment(
                    value: CardTab.page,
                    label: Text(l10n.startFromPageTab),
                  ),
                ],
                selected: {state.tab},
                onSelectionChanged: (s) => card.showTab(s.first),
              )
            else
              Text(l10n.startFromNoSections, style: text.bodyMedium),
            const SizedBox(height: ShravyaSpace.m),
            if (onSection)
              ..._sectionTab(l10n, state, card)
            else
              ..._pageTab(l10n, state, card),
            _message(l10n, state),
            const SizedBox(height: ShravyaSpace.m),
            FilledButton(
              // A disabled button still says why ("Enter a valid page"), so
              // its text keeps a readable contrast.
              style: FilledButton.styleFrom(
                disabledBackgroundColor: colors.chip,
                disabledForegroundColor: colors.text,
                minimumSize: const Size.fromHeight(ShravyaSize.minTouch),
              ),
              onPressed: state.result is CardReady ? card.choose : null,
              child: Text(_buttonLabel(l10n, state, onSection)),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _sectionTab(
    AppLocalizations l10n,
    CardState state,
    StartFromCard card,
  ) {
    final map = widget.map;
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    return [
      for (final s in shortList(map, state.section))
        SectionRow(
          section: s,
          selected: s.id == state.section,
          onTap: () => card.chooseSection(s.id),
        ),
      if (map.sections.length > 5)
        ListTile(
          contentPadding: EdgeInsets.zero,
          minTileHeight: ShravyaSize.minTouch,
          title: Text(
            l10n.startFromAllSections(map.sections.length),
            style: text.bodyLarge!.copyWith(color: colors.accentText),
          ),
          trailing: Icon(Icons.chevron_right, color: colors.accentText),
          onTap: () => context.push(Routes.previewSections),
        ),
      const SizedBox(height: ShravyaSpace.s),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(l10n.startFromOnlySection, style: text.bodyLarge),
        value: state.stop,
        onChanged: (on) => card.setStop(on ?? false),
      ),
    ];
  }

  List<Widget> _pageTab(
    AppLocalizations l10n,
    CardState state,
    StartFromCard card,
  ) {
    final map = widget.map;
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    final check = card.pageCheck(state);
    final startPage = wholeNumber(state.start);
    final startOk =
        startPage != null && startPage >= 1 && startPage <= map.totals.pages;
    final section = startOk ? sectionAt(map, startPage) : null;
    final hint = !startOk
        ? null
        : section == null
        ? hintPage(l10n, map, startPage)
        : l10n.startFromHintIn(section.title, hintPage(l10n, map, startPage));
    return [
      PageField(
        controller: _start,
        label: l10n.startFromStartAtPage,
        helper: pageRange(l10n, map),
        error: check is StartInvalid
            ? l10n.startFromPageInvalid(check.pageCount)
            : null,
        onChanged: card.typeStart,
      ),
      if (hint != null) ...[
        const SizedBox(height: ShravyaSpace.s),
        Text(
          hint,
          style: text.bodyMedium!.copyWith(color: colors.textSecondary),
        ),
      ],
      const SizedBox(height: ShravyaSpace.s),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(l10n.startFromStopAtPage, style: text.bodyLarge),
        value: state.stop,
        onChanged: (on) => card.setStop(on ?? false),
      ),
      if (state.stop)
        PageField(
          controller: _end,
          label: l10n.startFromEndPage,
          error: check is EndInvalid
              ? l10n.startFromEndInvalid(check.start, check.pageCount)
              : null,
          onChanged: card.typeEnd,
        ),
    ];
  }

  /// Skipped pages, or why there is nothing to choose (spec 5).
  Widget _message(AppLocalizations l10n, CardState state) {
    final text = Theme.of(context).textTheme;
    final line = switch (state.result) {
      CardReady(:final resolved) => skippedLine(l10n, resolved),
      CardNoTextFrom(:final page) => l10n.startFromNoTextFrom(page),
      CardNothing() => l10n.startFromNothing,
      CardWaiting() => null,
    };
    if (line == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: ShravyaSpace.s),
      child: Semantics(
        liveRegion: true,
        // 15 px, as paragraphs: 14 px fails the contrast check's sampling.
        child: Text(line, style: text.bodyLarge),
      ),
    );
  }

  String _buttonLabel(AppLocalizations l10n, CardState state, bool onSection) {
    final map = widget.map;
    if (onSection) {
      final s = state.section == null ? null : map.section(state.section!);
      if (s == null) return l10n.startFromTitle;
      final name = shortTitle(s.title);
      return state.stop
          ? l10n.startFromButtonSectionOnly(name)
          : l10n.startFromButtonSection(name);
    }
    return switch (ref.read(startFromCardProvider.notifier).pageCheck(state)) {
      PagesOk(:final start, :final end) when end != null =>
        l10n.startFromButtonRange(start, end),
      PagesOk(:final start) => l10n.startFromButtonPage(start),
      _ => l10n.startFromButtonInvalid,
    };
  }
}

/// One section in the list: its title (indented by level) and page.
class SectionRow extends StatelessWidget {
  const SectionRow({
    required this.section,
    required this.selected,
    required this.onTap,
    this.now = false,
    super.key,
  });

  final Section section;
  final bool selected;
  final VoidCallback onTap;

  /// The section being read (ST-16's Go to list): marked "Now".
  final bool now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    return Semantics(
      container: true,
      selected: selected,
      button: true,
      label: now
          ? l10n.goToSectionRowNow(
              l10n.startFromSectionRowLabel(section.title, section.startPage),
            )
          : l10n.startFromSectionRowLabel(section.title, section.startPage),
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(ShravyaRadii.small),
        child: Container(
          constraints: const BoxConstraints(minHeight: ShravyaSize.minTouch),
          padding: EdgeInsets.only(
            left: ShravyaSpace.s + (section.level - 1) * ShravyaSpace.l,
            right: ShravyaSpace.s,
          ),
          decoration: selected
              ? BoxDecoration(
                  color: colors.chip,
                  borderRadius: BorderRadius.circular(ShravyaRadii.small),
                )
              : null,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  section.title,
                  style: selected
                      ? text.bodyLarge!.copyWith(fontWeight: FontWeight.w600)
                      : text.bodyLarge,
                ),
              ),
              if (now) ...[
                const SizedBox(width: ShravyaSpace.s),
                Text(
                  l10n.goToNow,
                  style: text.labelLarge!.copyWith(color: colors.highlight),
                ),
              ],
              const SizedBox(width: ShravyaSpace.s),
              Text(
                l10n.startFromSectionPage(section.startPage),
                style: text.bodyMedium!.copyWith(color: colors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A page number field (also in ST-16's Go to sheet): digits only on the keyboard, the range under it.
class PageField extends StatelessWidget {
  const PageField({
    required this.controller,
    required this.label,
    required this.onChanged,
    this.helper,
    this.error,
    this.onSubmitted,
    this.helperStyle,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final String? helper;
  final String? error;
  final ValueChanged<String> onChanged;

  /// The keyboard's Done key.
  final ValueChanged<String>? onSubmitted;

  /// The style of the range and the message (in the error colour); 14 px
  /// unless given.
  final TextStyle? helperStyle;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    keyboardType: TextInputType.number,
    // A page number is short: bigger and bolder, so it reads at a glance.
    style: Theme.of(context).textTheme.titleMedium,
    inputFormatters: [LengthLimitingTextInputFormatter(6)],
    textInputAction: TextInputAction.done,
    decoration: InputDecoration(
      labelText: label,
      // The label shrinks above the number once one is typed: in the main
      // colour and bold, so it stays readable at the small size.
      floatingLabelStyle: Theme.of(context).textTheme.labelLarge,
      helperText: helper,
      // 14 px in the main colour: thin 13 px digits fail the contrast check
      // (as in ST-09's notes).
      helperStyle: helperStyle ?? Theme.of(context).textTheme.bodyMedium,
      errorStyle: (helperStyle ?? Theme.of(context).textTheme.bodyMedium!)
          .copyWith(color: Theme.of(context).colorScheme.error),
      errorText: error,
      errorMaxLines: 3,
      helperMaxLines: 2,
      // The outline needs 3:1 against the card (WCAG 1.4.11): the light
      // border colour is too faint for a field.
      border: const OutlineInputBorder(),
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(color: context.colors.textSecondary),
      ),
    ),
    onChanged: onChanged,
    onSubmitted: onSubmitted,
  );
}
