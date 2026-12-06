// The Library tab (ST-18 plan 3.5, spec 4.3, 4.4): the header and sort,
// the search field, the filter chips, the list (lazy, so 200 items are
// cheap), the empty states and the storage line.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../import/import_controller.dart';
import '../import/import_format.dart';
import '../import/import_state.dart';
import '../preview/preview_controller.dart';
import '../router.dart';
import '../shell/tab_scroll.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/tab_page.dart';
import 'library.dart';
import 'library_item_card.dart';
import 'library_menu.dart';
import 'library_store.dart';
import 'library_view.dart';

class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final controller = ref.watch(tabScrollControllersProvider)[AppTab.library]!;
    final all = ref.watch(libraryProvider);
    final shown = ref.watch(libraryShownProvider);
    final processing = ref.watch(libraryProcessingProvider);
    final reading = ref.watch(importControllerProvider) is ImportReading;
    final openId = ref.watch(readyImportIdProvider);

    // Nothing kept and nothing being read: the message alone (spec 4.3.5).
    final empty = all.isEmpty && !reading;
    final nothingShown = shown.isEmpty && processing == null;

    final slivers = <Widget>[
      if (empty) ...[
        SliverToBoxAdapter(child: ScreenTitle(l10n.libraryTitle)),
        const SliverToBoxAdapter(child: SizedBox(height: ShravyaSpace.xl)),
        const SliverToBoxAdapter(child: _EmptyLibrary()),
      ] else ...[
        const SliverToBoxAdapter(child: _Header()),
        const SliverToBoxAdapter(child: SizedBox(height: ShravyaSpace.l)),
        const SliverToBoxAdapter(child: _SearchField()),
        const SliverToBoxAdapter(child: SizedBox(height: ShravyaSpace.s)),
        const SliverToBoxAdapter(child: _FilterChips()),
        const SliverToBoxAdapter(child: SizedBox(height: ShravyaSpace.s)),
        if (processing != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: LibrarySize.itemGap),
              child: ProcessingCard(
                import: processing,
                onTap: () => context.go(Routes.import),
              ),
            ),
          ),
        if (nothingShown)
          const SliverToBoxAdapter(child: _NoMatch())
        else
          SliverList.separated(
            itemCount: shown.length,
            itemBuilder: (context, i) {
              final item = shown[i];
              return LibraryItemCard(
                key: ValueKey(item.id),
                item: item,
                open: item.id == openId,
                onTap: () => openItem(context, ref, item),
                onMore: () => showItemMenu(context, ref, item),
              );
            },
            separatorBuilder: (_, _) =>
                const SizedBox(height: LibrarySize.itemGap),
          ),
        if (all.isNotEmpty) SliverToBoxAdapter(child: _StorageLine(all)),
      ],
    ];

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        controller: controller,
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
      ),
    );
  }
}

/// Opens [item] in the preview (plan 3.2); files gone since the start:
/// "This document can't be opened. Delete it?" (spec 7).
Future<void> openItem(
  BuildContext context,
  WidgetRef ref,
  LibraryItem item,
) async {
  final library = ref.read(libraryProvider.notifier);
  final ok = await library.open(item.id);
  if (!context.mounted) return;
  if (ok) {
    context.go(Routes.preview);
    return;
  }
  await cantOpen(context, ref, item);
}

/// "This document can't be opened. Delete it?" (spec 7), for an item whose
/// files are gone since the start.
Future<void> cantOpen(
  BuildContext context,
  WidgetRef ref,
  LibraryItem item,
) async {
  final l10n = AppLocalizations.of(context);
  final delete = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(l10n.libraryCantOpen),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancelButton),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.libraryDeleteButton),
        ),
      ],
    ),
  );
  if (delete ?? false) {
    await ref.read(libraryProvider.notifier).delete(item.id);
  }
}

/// "Library", and the sort button showing the sort in use.
class _Header extends ConsumerWidget {
  const _Header();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final sort = ref.watch(libraryViewProvider.select((v) => v.sort));
    String name(LibrarySort s) => switch (s) {
      LibrarySort.played => l10n.librarySortPlayed,
      LibrarySort.added => l10n.librarySortAdded,
    };

    final button = PopupMenuButton<LibrarySort>(
      tooltip: '',
      initialValue: sort,
      onSelected: ref.read(libraryViewProvider.notifier).setSort,
      itemBuilder: (_) => [
        for (final s in LibrarySort.values)
          CheckedPopupMenuItem(
            value: s,
            checked: s == sort,
            child: Text(name(s)),
          ),
      ],
      child: Semantics(
        button: true,
        label: l10n.librarySortLabel(name(sort)),
        excludeSemantics: true,
        child: Container(
          // No alignment: it would stretch the button across the row.
          constraints: const BoxConstraints(minHeight: ShravyaSize.minTouch),
          padding: const EdgeInsets.symmetric(horizontal: ShravyaSpace.m),
          decoration: BoxDecoration(
            color: colors.card,
            border: Border.all(color: colors.border),
            borderRadius: BorderRadius.circular(ShravyaRadii.small),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  name(sort),
                  style: withWeight(
                    text.bodySmall!,
                    600,
                  ).copyWith(color: colors.text),
                ),
              ),
              const SizedBox(width: ShravyaSpace.xs),
              Icon(Icons.expand_more, size: 18, color: colors.textSecondary),
            ],
          ),
        ),
      ),
    );

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: ShravyaSpace.s,
      spacing: ShravyaSpace.m,
      children: [ScreenTitle(l10n.libraryTitle), button],
    );
  }
}

class _SearchField extends ConsumerStatefulWidget {
  const _SearchField();

  @override
  ConsumerState<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends ConsumerState<_SearchField> {
  late final TextEditingController _text = TextEditingController(
    text: ref.read(libraryViewProvider).search,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    // "Show all" empties the field too.
    ref.listen(libraryViewProvider.select((v) => v.search), (_, next) {
      if (_text.text != next) _text.text = next;
    });
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(ShravyaRadii.medium - 4),
      borderSide: BorderSide(color: colors.border),
    );
    return Semantics(
      label: l10n.librarySearchLabel,
      textField: true,
      child: TextField(
        controller: _text,
        onChanged: ref.read(libraryViewProvider.notifier).setSearch,
        textInputAction: TextInputAction.search,
        style: text.bodyLarge,
        decoration: InputDecoration(
          hintText: l10n.librarySearchHint,
          hintStyle: text.bodyLarge!.copyWith(color: colors.textSecondary),
          filled: true,
          fillColor: colors.card,
          constraints: const BoxConstraints(
            minHeight: LibrarySize.searchHeight,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: ShravyaSpace.m,
            vertical: ShravyaSpace.m,
          ),
          prefixIcon: Icon(Icons.search, size: 18, color: colors.textSecondary),
          suffixIcon: ValueListenableBuilder(
            valueListenable: _text,
            builder: (context, value, _) => value.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: l10n.librarySearchClear,
                    icon: Icon(Icons.close, color: colors.textSecondary),
                    onPressed: () {
                      _text.clear();
                      ref.read(libraryViewProvider.notifier).setSearch('');
                    },
                  ),
          ),
          border: border,
          enabledBorder: border,
          focusedBorder: border.copyWith(
            borderSide: BorderSide(color: colors.selectedOutline, width: 1.5),
          ),
        ),
      ),
    );
  }
}

/// All, Processing, Completed, Favorites; they scroll sideways when they
/// don't fit (spec 5).
class _FilterChips extends ConsumerWidget {
  const _FilterChips();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final chosen = ref.watch(libraryViewProvider.select((v) => v.filter));
    final names = {
      LibraryFilter.all: l10n.libraryFilterAll,
      LibraryFilter.processing: l10n.libraryFilterProcessing,
      LibraryFilter.completed: l10n.libraryFilterCompleted,
      LibraryFilter.favorites: l10n.libraryFilterFavorites,
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (final MapEntry(key: f, value: name) in names.entries)
            Padding(
              padding: const EdgeInsets.only(right: ShravyaSpace.s),
              child: _Chip(
                name,
                selected: f == chosen,
                onTap: () =>
                    ref.read(libraryViewProvider.notifier).setFilter(f),
              ),
            ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text, {required this.selected, required this.onTap});

  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final style = Theme.of(context).textTheme.bodySmall!;
    final radius = BorderRadius.circular(ShravyaRadii.round);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        // The pill is 36 high (mockup); the touch area is 48.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: ShravyaSize.minTouch),
          child: Center(
            widthFactor: 1,
            child: Container(
              constraints: const BoxConstraints(
                minHeight: LibrarySize.chipHeight,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: ShravyaSpace.l - 2,
                vertical: ShravyaSpace.xs,
              ),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? colors.text : colors.card,
                borderRadius: radius,
                border: selected ? null : Border.all(color: colors.border),
              ),
              child: Text(
                text,
                style: withWeight(
                  style,
                  selected ? 600 : 500,
                ).copyWith(color: selected ? colors.background : colors.text),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyLibrary extends ConsumerWidget {
  const _EmptyLibrary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.all(ShravyaSpace.xl),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(ShravyaRadii.medium),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.libraryEmpty,
            style: Theme.of(context).textTheme.bodyLarge!
                .copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: ShravyaSpace.l),
          FilledButton(
            // Home opens the import screen when the copy starts (ST-09).
            onPressed: () =>
                ref.read(importControllerProvider.notifier).pickFile(),
            child: Text(l10n.libraryEmptyButton),
          ),
        ],
      ),
    );
  }
}

class _NoMatch extends ConsumerWidget {
  const _NoMatch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ShravyaSpace.xl),
      child: Column(
        children: [
          Text(
            l10n.libraryNoMatch,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge!
                .copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: ShravyaSpace.s),
          TextButton(
            onPressed: () {
              final view = ref.read(libraryViewProvider.notifier);
              view.setFilter(LibraryFilter.all);
              view.setSearch('');
            },
            child: Text(l10n.libraryShowAll),
          ),
        ],
      ),
    );
  }
}

/// "4 documents · 38 MB on this phone" (spec 4.3.6).
class _StorageLine extends StatelessWidget {
  const _StorageLine(this.items);

  final List<LibraryItem> items;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bytes = items.fold<int>(0, (n, i) => n + i.sizeBytes);
    return Padding(
      padding: const EdgeInsets.only(top: ShravyaSpace.l),
      child: Text(
        l10n.libraryStorage(items.length, formatSize(l10n, bytes)),
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall!
            .copyWith(color: context.colors.textSecondary),
      ),
    );
  }
}
