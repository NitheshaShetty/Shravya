// "Resume from…" in the item menu (ST-18 spec 4.5.1, plan 3.6): ST-16's Go
// to sheet with a "Last position" row above its tabs. The last position
// reads as Home's Play does (ST-17); a section or a page is a Go to from
// the saved place (`goTo.startAt`). Either opens the item first, and the
// player.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../../l10n/app_localizations.dart';
import '../go_to/go_to.dart';
import '../go_to/go_to_sheet.dart';
import '../import/import_controller.dart';
import '../preview/preview_controller.dart';
import '../preview/preview_document.dart';
import '../reading/reading_controller.dart';
import '../router.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'library.dart';
import 'library_screen.dart' show cantOpen;
import 'library_store.dart';

/// The words of the "Last position" row: the saved place, "Start: page 1"
/// (or the choice's first page) when never played, "From the start" when
/// finished.
String lastPositionLine(AppLocalizations l, LibraryItem item, Manifest map) {
  final place = item.place;
  if (place == null) {
    final first = switch (item.scope) {
      PageRangeScope(:final startPage) => startPage,
      SectionOnlyScope(:final section) => map.section(section)?.startPage ?? 1,
      _ => 1,
    };
    return l.libraryResumeStart(first);
  }
  if (place.finished) return l.libraryResumeAgain;
  final at = place.position;
  final title = at.section == null ? null : map.section(at.section!)?.title;
  return title == null
      ? l.libraryResumeLastPage(at.page)
      : l.libraryResumeLastSection(title, at.page);
}

Future<void> resumeFrom(
  BuildContext context,
  WidgetRef ref,
  LibraryItem item,
) async {
  final map = await _map(ref, item.id);
  if (!context.mounted) return;
  if (map == null) return cantOpen(context, ref, item);
  final l10n = AppLocalizations.of(context);
  final colors = context.colors;
  GoToTarget? target;
  var last = false;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: colors.background,
    builder: (sheet) => GoToSheet(
      map: map,
      title: l10n.libraryResumeTitle,
      current: item.place?.finished ?? true
          ? null
          : item.place?.position.section,
      onChoose: (t) => target = t,
      top: _LastPosition(
        lastPositionLine(l10n, item, map),
        onTap: () {
          last = true;
          Navigator.of(sheet).pop();
        },
      ),
    ),
  );
  if (!context.mounted || (!last && target == null)) return;

  final library = ref.read(libraryProvider.notifier);
  if (!await library.open(item.id)) {
    if (context.mounted) await cantOpen(context, ref, item);
    return;
  }
  // The opened item's text, before reading.
  await ref.read(previewDocumentProvider.future);
  if (!context.mounted) return;
  final chosen = target;
  if (chosen == null) {
    unawaited(ref.read(readingProvider.notifier).play());
  } else {
    unawaited(ref.read(goToProvider.notifier).startAt(chosen));
  }
  unawaited(context.push(Routes.player));
}

/// The item's map: the open document's, else read from its folder; null
/// when it can't be read.
Future<Manifest?> _map(WidgetRef ref, String id) async {
  if (ref.read(readyImportIdProvider) == id) {
    return (await ref.read(previewDocumentProvider.future))?.map;
  }
  try {
    final doc = await PreviewDocument.open(
      ref.read(importStoreProvider).folder(id),
    );
    doc.dispose();
    return doc.map;
  } on Object {
    return null;
  }
}

class _LastPosition extends StatelessWidget {
  const _LastPosition(this.text, {required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(ShravyaRadii.small);
    return Semantics(
      button: true,
      child: Material(
        color: colors.card,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: colors.border),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: ShravyaSize.minTouch),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ShravyaSpace.l,
                vertical: ShravyaSpace.m,
              ),
              child: Row(
                children: [
                  Icon(Icons.play_arrow_rounded, color: colors.accentText),
                  const SizedBox(width: ShravyaSpace.m),
                  Expanded(
                    child: Text(
                      text,
                      style: withWeight(
                        Theme.of(context).textTheme.bodyLarge!,
                        600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
