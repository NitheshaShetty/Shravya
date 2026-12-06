// The preview screen (ST-10 spec 4.1 to 4.5, plan 3.4): the header, then the
// text page by page, built only near the screen.
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart'
    show GoRouterHelper, StatefulNavigationShell;
import 'package:material_ui/material_ui.dart';
import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:super_sliver_list/super_sliver_list.dart';

import '../shell/tab_scroll.dart';
import '../library/library.dart';
import '../library/library_store.dart' show shownTitle;
import '../../l10n/app_localizations.dart';
import '../import/import_state.dart';
import '../import/message_text.dart';
import '../reading/listening_bar.dart';
import '../resume/kept_document.dart';
import '../reading/reading_controller.dart';
import '../router.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../voices/document_voice_view.dart';
import '../start_from/start_from_view.dart';
import 'listening_time.dart';
import 'preview_controller.dart';
import 'preview_document.dart';
import 'start_point.dart';

/// Blocks longer than this are drawn as several pieces (spec 5).
const pieceLength = 2000;

/// The sheet shows this much of the chosen paragraph (plan 3.4).
const excerptLength = 120;

class PreviewScreen extends ConsumerStatefulWidget {
  const PreviewScreen({super.key});

  @override
  ConsumerState<PreviewScreen> createState() => _PreviewScreenState();
}

/// A block on screen: where it is, so the reading place can be kept.
typedef _Anchor = ({String id, int page, double top});

class _PreviewScreenState extends ConsumerState<PreviewScreen> {
  final _scroll = ScrollController();
  final _list = ListController();
  final _listKey = GlobalKey();

  /// The blocks built now, by id.
  final _built = <String, _BlockTileState>{};

  /// The text follows the block being read, until the user scrolls
  /// (ST-13 spec 4.7).
  bool _following = true;
  late final ReadingController _reading;

  @override
  void initState() {
    super.initState();
    _reading = ref.read(readingProvider.notifier);
  }

  @override
  void dispose() {
    // Leaving the preview stops reading (ST-13 spec Q3). Providers can't
    // change while the tree is being torn down, so just after.
    final reading = _reading;
    Future.microtask(reading.stop);
    _scroll.dispose();
    _list.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ready = ref.watch(openDocumentProvider)?.ready;
    final doc = ref.watch(previewDocumentProvider);

    // The document closed (deleted from the library, ST-18): back to Home.
    // When the Library tab is in front, the Home tab is reset quietly and
    // the user stays where they are.
    ref.listen(openDocumentProvider, (_, next) {
      if (next != null) return;
      final shell = StatefulNavigationShell.maybeOf(context);
      if (shell == null || shell.widget.currentIndex == AppTab.home.index) {
        context.go(Routes.home);
      } else {
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
    });

    // Show skipped text (spec 4.4): the old layout is still on screen here,
    // so note the paragraph at the top and put it back after the change.
    ref.listen(previewControllerProvider.select((s) => s.showSkipped), (_, on) {
      final anchor = _topBlock(keepSkipped: on);
      if (anchor != null) _afterFrame(() => _restore(anchor, 0));
    });

    // The card chose a scope (ST-11 spec 4.4): show its start near the top.
    ref.listen(previewControllerProvider.select((s) => s.jumps), (_, _) {
      final start = ref.read(previewControllerProvider).start;
      if (start == null) return;
      _afterFrame(
        () => _restore((
          id: start.block,
          page: start.page,
          top: ShravyaSpace.l,
        ), 0),
      );
    });

    // Reading moved to another block: keep it on screen.
    ref.listen(readingProvider.select((s) => s.position?.block), (_, _) {
      final s = ref.read(readingProvider);
      if (!_following || !s.active || s.position == null) return;
      _afterFrame(() => _show(s.position!));
    });
    ref.listen(readingProvider.select((s) => s.active), (_, active) {
      if (active && !_following) setState(() => _following = true);
    });

    final reading = ref.watch(readingProvider);
    // Back closes the preview; the document stays in the library (ST-18
    // plan 3.3).
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        top: false,
        bottom: false,
        child: switch ((ready, doc)) {
          (ImportReady ready, AsyncData(value: final doc?)) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: NotificationListener<UserScrollNotification>(
                  onNotification: (n) {
                    if (n.direction != ScrollDirection.idle &&
                        _following &&
                        ref.read(readingProvider).active) {
                      setState(() => _following = false);
                    }
                    return false;
                  },
                  child: _text(l10n, ready, doc),
                ),
              ),
              // Pinned under the text, so Pause is always in reach
              // (ST-13 spec 4.7).
              ListeningBar(
                map: doc.map,
                onBackToText: reading.active && !_following
                    ? _backToText
                    : null,
              ),
            ],
          ),
          (_, AsyncError()) => Padding(
            padding: const EdgeInsets.all(ShravyaSpace.screen),
            child: Text(l10n.previewBroken),
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }

  Widget _text(AppLocalizations l10n, ImportReady ready, PreviewDocument doc) {
    final settings = ref.watch(previewControllerProvider);
    return Scrollbar(
      controller: _scroll,
      interactive: true,
      thumbVisibility: true,
      child: SuperListView.builder(
        key: _listKey,
        controller: _scroll,
        listController: _list,
        padding: const EdgeInsets.fromLTRB(
          ShravyaSpace.screen,
          ShravyaSpace.s,
          ShravyaSpace.screen,
          ShravyaSpace.screen,
        ),
        itemCount: doc.pageCount + 1,
        extentEstimation: (i, _) =>
            i == null || i == 0 ? _headerEstimate : _pageEstimate(doc.map, i),
        itemBuilder: (context, i) {
          if (i == 0) {
            return _Header(
              ready: ready,
              map: doc.map,
              settings: settings,
              onShowSkipped: _setShowSkipped,
              onReset: ref.read(previewControllerProvider.notifier).reset,
            );
          }
          return ListenableBuilder(
            listenable: doc.cache,
            builder: (context, _) => _PageItem(
              map: doc.map,
              page: i,
              text: doc.page(i),
              settings: settings,
              built: _built,
              onChoose: (b) => _choose(doc.map, b),
            ),
          );
        },
      ),
    );
  }

  // Title, facts, notes, the voice row (ST-12), the "Start from" card
  // (ST-11) and the switch.
  static const _headerEstimate = 830.0;

  static double _pageEstimate(Manifest map, int page) {
    final blocks = page <= map.pages.length
        ? map.pages[page - 1].blockCount
        : 0;
    return 40 + blocks * 72.0;
  }

  void _setShowSkipped(bool on) =>
      ref.read(previewControllerProvider.notifier).showSkipped(on);

  /// The first block whose bottom is below the top of the list, skipping
  /// blocks that are about to be hidden.
  _Anchor? _topBlock({required bool keepSkipped}) {
    final top = _listTop();
    if (top == null) return null;
    _Anchor? best;
    for (final tile in _built.values) {
      final y = tile.top(top);
      if (y == null || y.$2 <= 0) continue;
      final b = tile.widget.block;
      if (!keepSkipped && b.role != BlockRole.body) continue;
      if (best == null || y.$1 < best.top) {
        best = (id: b.id, page: b.page, top: y.$1);
      }
    }
    return best;
  }

  double? _listTop() {
    final box = _listKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached) return null;
    return box.localToGlobal(Offset.zero).dy;
  }

  void _restore(_Anchor anchor, int attempt) {
    if (!mounted || !_scroll.hasClients || attempt > 4) return;
    final top = _listTop();
    final y = top == null ? null : _built[anchor.id]?.top(top);
    if (y == null) {
      // Not built: jump to its page first, then fine-tune.
      if (_list.isAttached) {
        _list.jumpToItem(
          index: anchor.page,
          scrollController: _scroll,
          alignment: 0,
        );
      }
      _afterFrame(() => _restore(anchor, attempt + 1));
      return;
    }
    final diff = y.$1 - anchor.top;
    if (diff.abs() < 0.5) return;
    final pos = _scroll.position;
    _scroll.jumpTo(
      (pos.pixels + diff).clamp(pos.minScrollExtent, pos.maxScrollExtent),
    );
    _afterFrame(() => _restore(anchor, attempt + 1));
  }

  /// Brings [at]'s block on screen, near the top, unless it is already in
  /// view.
  void _show(Position at) {
    final top = _listTop();
    final y = top == null ? null : _built[at.block]?.top(top);
    if (y != null && _scroll.hasClients) {
      final height = _scroll.position.viewportDimension;
      if (y.$1 >= 0 && y.$2 <= height) return;
    }
    _restore((id: at.block, page: at.page, top: ShravyaSpace.l), 0);
  }

  void _backToText() {
    setState(() => _following = true);
    final at = ref.read(readingProvider).position;
    if (at != null) _afterFrame(() => _show(at));
  }

  void _afterFrame(VoidCallback f) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => f())
      ..scheduleFrame();
  }

  // Start listening from here (spec 4.5).
  Future<void> _choose(Manifest map, Block block) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      // Large text: the sheet may grow past half the screen, and scrolls.
      isScrollControlled: true,
      builder: (_) => _StartSheet(map: map, block: block),
    );
    if (ok ?? false) {
      await ref
          .read(previewControllerProvider.notifier)
          .chooseStart(map, block);
    }
  }
}

/// Title, facts, start line, notes and the switch (spec 4.2, plan 3.4).
class _Header extends ConsumerWidget {
  const _Header({
    required this.ready,
    required this.map,
    required this.settings,
    required this.onShowSkipped,
    required this.onReset,
  });

  final ImportReady ready;
  final Manifest map;
  final PreviewSettings settings;
  final ValueChanged<bool> onShowSkipped;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    final title =
        ref.watch(documentTitleProvider) ??
        shownTitle(map.title, map.source.fileName);
    final start = settings.start;
    final note = ready.note;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: text.headlineSmall,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(height: ShravyaSpace.s),
        Text(
          headerLine(l10n, map, ready.spokenWords),
          style: text.bodyMedium!.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: ShravyaSpace.m),
        Semantics(
          liveRegion: true,
          child: Text(scopeLine(l10n, map, settings), style: text.labelLarge),
        ),
        if (start != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: ShravyaSpace.s),
                minimumSize: const Size(0, ShravyaSize.minTouch),
              ),
              onPressed: onReset,
              child: Text(l10n.previewStartFromBeginning),
            ),
          ),
        if (note != null) ...[
          const SizedBox(height: ShravyaSpace.m),
          Text(messageText(l10n, note).body, style: text.bodyMedium),
        ],
        const SizedBox(height: ShravyaSpace.l),
        const DocumentVoiceRow(),
        const SizedBox(height: ShravyaSpace.m),
        StartFromView(map: map),
        const SizedBox(height: ShravyaSpace.s),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.previewShowSkipped, style: text.bodyLarge),
          value: settings.showSkipped,
          onChanged: onShowSkipped,
        ),
        Divider(color: colors.border, height: 1),
        const SizedBox(height: ShravyaSpace.l),
      ],
    );
  }
}

/// The line under the header: what will play (ST-11 spec 4.4).
String scopeLine(AppLocalizations l, Manifest map, PreviewSettings settings) {
  final r = settings.resolved;
  if (r == null) return l.previewStartsAtBeginning;
  final start = r.start.page;
  switch (settings.scope) {
    case StartFromScope(target: SectionTarget(:final section)):
      final title = map.section(section)?.title;
      return title == null
          ? l.previewStartsAtPage(start)
          : l.previewStartsAtSection(title, start);
    case SectionOnlyScope(:final section):
      final title = map.section(section)?.title ?? '';
      final end = r.endBlock == null ? null : pageOfBlockId(r.endBlock!);
      return end == null || end == start
          ? l.previewPlaysSectionPage(title, start)
          : l.previewPlaysSection(title, start, end);
    case PageRangeScope(:final startPage, :final endPage):
      return startPage == endPage
          ? l.previewPlaysPage(startPage)
          : l.previewPlaysPages(startPage, endPage);
    case StartFromScope() || WholeScope():
      return l.previewStartsAtPage(start);
  }
}

/// "Page 12", "Page 12 (printed 4)", "Page 12 (approx.)", "Virtual page 12".
String pageLabel(AppLocalizations l, Manifest map, int page) {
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
          ? l.previewPage(page)
          : l.previewPagePrinted(page, printed);
  }
}

String roleLabel(AppLocalizations l, BlockRole role) => switch (role) {
  BlockRole.header => l.previewRoleHeader,
  BlockRole.footer => l.previewRoleFooter,
  BlockRole.pageNumber => l.previewRolePageNumber,
  BlockRole.reference => l.previewRoleReference,
  BlockRole.body => '',
};

/// Splits [s] into pieces of at most [size] characters, at a space when
/// there is one near the end of a piece.
List<String> pieces(String s, [int size = pieceLength]) {
  if (s.length <= size) return [s];
  final out = <String>[];
  var start = 0;
  while (s.length - start > size) {
    var end = start + size;
    final space = s.lastIndexOf(' ', end);
    if (space > start + size ~/ 2) end = space + 1;
    out.add(s.substring(start, end));
    start = end;
  }
  out.add(s.substring(start));
  return out;
}

/// One page: its label, then its blocks (or a line saying why there are none).
class _PageItem extends StatelessWidget {
  const _PageItem({
    required this.map,
    required this.page,
    required this.text,
    required this.settings,
    required this.built,
    required this.onChoose,
  });

  final Manifest map;
  final int page;
  final PageText text;
  final PreviewSettings settings;
  final Map<String, _BlockTileState> built;
  final ValueChanged<Block> onChoose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = Theme.of(context).textTheme;
    final colors = context.colors;
    final muted = style.bodyMedium!.copyWith(color: colors.textSecondary);
    return Padding(
      padding: const EdgeInsets.only(bottom: ShravyaSpace.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              pageLabel(l10n, map, page),
              style: withWeight(
                style.bodyMedium!,
                600,
              ).copyWith(color: colors.textSecondary),
            ),
          ),
          const SizedBox(height: ShravyaSpace.s),
          ...switch (text) {
            PageLoading() => [
              Semantics(
                container: true,
                label: l10n.previewLoading(page),
                child: Container(
                  height: _PreviewScreenState._pageEstimate(map, page) - 40,
                  decoration: BoxDecoration(
                    color: colors.chip,
                    borderRadius: BorderRadius.circular(ShravyaRadii.small),
                  ),
                ),
              ),
            ],
            PageBroken() => [Text(l10n.previewBroken, style: muted)],
            PageBlocks(blocks: final blocks) when blocks.isEmpty => [
              Text(l10n.previewNoText, style: muted),
            ],
            PageBlocks(:final blocks) => [
              for (final b in blocks)
                if (settings.showSkipped || b.role == BlockRole.body)
                  _BlockTile(
                    key: ValueKey(b.id),
                    block: b,
                    startsHere: settings.start?.block == b.id,
                    endsHere: settings.resolved?.endBlock == b.id,
                    built: built,
                    onTap: canStartAt(b) ? () => onChoose(b) : null,
                  ),
            ],
          },
        ],
      ),
    );
  }
}

/// One block, styled by kind; excluded blocks muted and labelled.
class _BlockTile extends StatefulWidget {
  const _BlockTile({
    super.key,
    required this.block,
    required this.startsHere,
    required this.endsHere,
    required this.built,
    required this.onTap,
  });

  final Block block;
  final bool startsHere;

  /// The last block of a scope that stops (ST-11 spec 4.4).
  final bool endsHere;
  final Map<String, _BlockTileState> built;
  final VoidCallback? onTap;

  @override
  State<_BlockTile> createState() => _BlockTileState();
}

class _BlockTileState extends State<_BlockTile> {
  @override
  void initState() {
    super.initState();
    widget.built[widget.block.id] = this;
  }

  @override
  void didUpdateWidget(_BlockTile old) {
    super.didUpdateWidget(old);
    if (old.block.id != widget.block.id) {
      if (identical(widget.built[old.block.id], this)) {
        widget.built.remove(old.block.id);
      }
      widget.built[widget.block.id] = this;
    }
  }

  @override
  void dispose() {
    if (identical(widget.built[widget.block.id], this)) {
      widget.built.remove(widget.block.id);
    }
    super.dispose();
  }

  /// Top and bottom relative to [listTop], or null when not laid out.
  (double, double)? top(double listTop) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final y = box.localToGlobal(Offset.zero).dy - listTop;
    return (y, y + box.size.height);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final b = widget.block;
    final textTheme = Theme.of(context).textTheme;
    final colors = context.colors;
    final skipped = b.role != BlockRole.body;
    var style = switch (b.kind) {
      BlockKind.heading => textTheme.titleMedium!,
      BlockKind.caption => textTheme.bodyMedium!,
      _ => textTheme.bodyLarge!,
    };
    if (skipped) style = style.copyWith(color: colors.textSecondary);
    final parts = pieces(b.text);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final p in parts) Text(p, style: style)],
    );
    final semantics = [
      if (widget.startsHere) l10n.previewStartsHere,
      if (skipped) l10n.previewSkippedLabel(roleLabel(l10n, b.role)),
      b.text,
      if (widget.endsHere) l10n.previewEndsHere,
    ].join('\n');
    return Semantics(
      container: true,
      label: semantics,
      onTap: widget.onTap,
      onTapHint: widget.onTap == null ? null : l10n.previewChooseStartHint,
      excludeSemantics: true,
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(ShravyaRadii.small),
        child: Container(
          // One-line paragraphs are still a full touch target.
          constraints: const BoxConstraints(minHeight: ShravyaSize.minTouch),
          padding: const EdgeInsets.symmetric(
            horizontal: ShravyaSpace.s,
            vertical: ShravyaSpace.s,
          ),
          decoration: widget.startsHere || widget.endsHere
              ? BoxDecoration(
                  color: colors.chip,
                  borderRadius: BorderRadius.circular(ShravyaRadii.small),
                )
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.startsHere) ...[
                _Tag(l10n.previewStartsHere, accent: true),
                const SizedBox(height: ShravyaSpace.xs),
              ],
              if (skipped) ...[
                _Tag(roleLabel(l10n, b.role)),
                const SizedBox(height: ShravyaSpace.xs),
              ],
              if (b.kind == BlockKind.listItem)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('•  ', style: style),
                    Expanded(child: body),
                  ],
                )
              else
                body,
              if (widget.endsHere) ...[
                const SizedBox(height: ShravyaSpace.xs),
                _Tag(l10n.previewEndsHere, accent: true),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A small label: a role ("Header") or "Starts here".
class _Tag extends StatelessWidget {
  const _Tag(this.label, {this.accent = false});

  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: ShravyaSpace.s,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: accent ? colors.accent : colors.chip,
        borderRadius: BorderRadius.circular(ShravyaRadii.round),
      ),
      child: Text(
        label,
        style: withWeight(
          text.bodySmall!,
          600,
        ).copyWith(color: accent ? colors.onAccent : colors.accentText),
      ),
    );
  }
}

/// "Start listening from here" and Cancel, with the start of the paragraph.
class _StartSheet extends StatelessWidget {
  const _StartSheet({required this.map, required this.block});

  final Manifest map;
  final Block block;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final t = block.text.trim();
    final excerpt = t.length > excerptLength
        ? '${t.substring(0, excerptLength).trimRight()}…'
        : t;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          ShravyaSpace.screen,
          0,
          ShravyaSpace.screen,
          ShravyaSpace.screen,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(pageLabel(l10n, map, block.page), style: text.labelLarge),
            const SizedBox(height: ShravyaSpace.s),
            Text(excerpt, style: text.bodyLarge),
            const SizedBox(height: ShravyaSpace.xl),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.previewStartHere),
            ),
            const SizedBox(height: ShravyaSpace.m),
            OutlinedButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancelButton),
            ),
          ],
        ),
      ),
    );
  }
}
