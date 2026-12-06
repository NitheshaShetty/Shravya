// The Go to sheet (ST-16 spec 4.2, plan 3.4): ST-11's Section and Page tabs,
// without the stop option. Choosing closes the sheet and jumps.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../../l10n/app_localizations.dart';
import '../player/player_screen.dart' show sectionIndex;
import '../reading/reading_controller.dart';
import '../start_from/page_input.dart';
import '../start_from/section_facts.dart';
import '../start_from/start_from_view.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'go_to.dart';

enum GoToTab { section, page }

/// Opens the sheet over the player. Closing it without choosing changes
/// nothing (spec 4.2.6).
Future<void> showGoToSheet(BuildContext context, Manifest map) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: PlayerColors.background,
      builder: (_) => Theme(
        data: playerTheme(),
        child: GoToSheet(map: map),
      ),
    );

class GoToSheet extends ConsumerStatefulWidget {
  const GoToSheet({
    required this.map,
    this.title,
    this.top,
    this.current,
    this.onChoose,
    super.key,
  });

  final Manifest map;

  /// The heading; "Go to" by default. The Library's "Resume from…" sheet
  /// (ST-18) sets it, puts a "Last position" row on [top], marks the saved
  /// place's section as [current] and chooses with [onChoose] (the sheet
  /// is closed first). By default a choice is a Go to.
  final String? title;
  final Widget? top;
  final String? current;
  final void Function(GoToTarget target)? onChoose;

  @override
  ConsumerState<GoToSheet> createState() => _GoToSheetState();
}

class _GoToSheetState extends ConsumerState<GoToSheet> {
  late GoToTab _tab = widget.map.sections.isEmpty
      ? GoToTab.page
      : GoToTab.section;
  final _page = TextEditingController();
  ScrollController? _scroll;

  @override
  void dispose() {
    _page.dispose();
    _scroll?.dispose();
    super.dispose();
  }

  /// Closes the sheet, then jumps.
  void _go(GoToTarget target) {
    final goTo = ref.read(goToProvider.notifier);
    final choose = widget.onChoose;
    Navigator.of(context).pop();
    if (choose != null) {
      choose(target);
    } else {
      goTo.go(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    final media = MediaQuery.of(context);
    final hasSections = widget.map.sections.isNotEmpty;
    // Most of the screen, less the keyboard: long lists scroll inside.
    final height = (media.size.height * 0.85 - media.viewInsets.bottom).clamp(
      240.0,
      double.infinity,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            ShravyaSpace.screen,
            0,
            ShravyaSpace.screen,
            ShravyaSpace.l,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  widget.title ?? l10n.goToTitle,
                  style: text.titleLarge,
                ),
              ),
              const SizedBox(height: ShravyaSpace.m),
              if (widget.top case final top?) ...[
                top,
                const SizedBox(height: ShravyaSpace.m),
              ],
              if (hasSections)
                SegmentedButton<GoToTab>(
                  showSelectedIcon: false,
                  style: ButtonStyle(
                    foregroundColor: WidgetStatePropertyAll(colors.text),
                    backgroundColor: WidgetStateProperty.resolveWith(
                      (states) => states.contains(WidgetState.selected)
                          ? colors.chip
                          : colors.background,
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
                      value: GoToTab.section,
                      label: Text(l10n.startFromSectionTab),
                    ),
                    ButtonSegment(
                      value: GoToTab.page,
                      label: Text(l10n.startFromPageTab),
                    ),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (s) => setState(() => _tab = s.first),
                )
              else
                Text(l10n.startFromNoSections, style: text.bodyLarge),
              const SizedBox(height: ShravyaSpace.m),
              Expanded(
                child: _tab == GoToTab.section && hasSections
                    ? _sections()
                    : _pageTab(l10n),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The section being read, from where reading is now.
  String? _nowSection() {
    if (widget.onChoose != null) return widget.current;
    final reading = ref.read(readingProvider);
    final at = reading.position;
    if (at == null) return null;
    final i = sectionIndex(widget.map.sections, at);
    return i < 0 ? null : widget.map.sections[i].id;
  }

  Widget _sections() {
    final sections = widget.map.sections;
    final now = _nowSection();
    // Opens with the section being read in view, two rows above it.
    _scroll ??= ScrollController(
      initialScrollOffset:
          ((sections.indexWhere((s) => s.id == now)) - 2).clamp(0, 1 << 30) *
          ShravyaSize.minTouch,
    );
    return Scrollbar(
      controller: _scroll,
      interactive: true,
      child: ListView.builder(
        controller: _scroll,
        itemCount: sections.length,
        itemBuilder: (context, i) {
          final s = sections[i];
          return SectionRow(
            section: s,
            selected: s.id == now,
            now: s.id == now,
            onTap: () => _go(SectionGoTo(s.id)),
          );
        },
      ),
    );
  }

  Widget _pageTab(AppLocalizations l10n) {
    final map = widget.map;
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    final check = checkPages(_page.text, null, map.totals.pages);
    final page = check is PagesOk ? check.start : null;
    final section = page == null ? null : sectionAt(map, page);
    final hint = page == null
        ? null
        : section == null
        ? hintPage(l10n, map, page)
        : l10n.startFromHintIn(section.title, hintPage(l10n, map, page));
    void submit() {
      if (page != null) _go(PageGoTo(page));
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: ShravyaSpace.s),
          PageField(
            controller: _page,
            label: l10n.goToPageLabel,
            helper: pageRange(l10n, map),
            // 15 px: thin 14 px light text on the dark sheet fails the
            // contrast check's sampling (the colours pass: see the test).
            helperStyle: text.bodyLarge,
            error: check is StartInvalid
                ? l10n.startFromPageInvalid(check.pageCount)
                : null,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => submit(),
          ),
          if (hint != null) ...[
            const SizedBox(height: ShravyaSpace.s),
            Text(
              hint,
              style: text.bodyMedium!.copyWith(color: colors.textSecondary),
            ),
          ],
          const SizedBox(height: ShravyaSpace.l),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: PlayerColors.accent,
              foregroundColor: PlayerColors.text,
              // A disabled button still reads "Go to page", so its text
              // keeps a readable contrast.
              disabledBackgroundColor: colors.chip,
              disabledForegroundColor: colors.text,
              minimumSize: const Size.fromHeight(ShravyaSize.minTouch),
            ),
            onPressed: page == null ? null : submit,
            child: Text(
              page == null ? l10n.goToPageLabel : l10n.goToPageButton(page),
            ),
          ),
        ],
      ),
    );
  }
}
