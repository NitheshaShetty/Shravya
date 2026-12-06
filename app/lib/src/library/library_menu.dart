// An item's menu on the Library tab (ST-18 spec 4.5, plan 3.6), from More
// or a long press, and the rename dialog.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'library.dart';
import 'library_store.dart';
import 'resume_from_sheet.dart';

/// The longest name a rename keeps (spec 4.5.2).
const maxTitleLength = 120;

enum _Action { resume, rename, favourite, delete }

Future<void> showItemMenu(
  BuildContext context,
  WidgetRef ref,
  LibraryItem item,
) async {
  final l10n = AppLocalizations.of(context);
  // The list may have changed since the card was built.
  final now = ref.read(libraryProvider.notifier).item(item.id) ?? item;
  final starred = now.info.favourite;
  final action = await showModalBottomSheet<_Action>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.play_circle_outline),
            title: Text(l10n.libraryMenuResumeFrom),
            onTap: () => Navigator.of(context).pop(_Action.resume),
          ),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: Text(l10n.libraryMenuRename),
            onTap: () => Navigator.of(context).pop(_Action.rename),
          ),
          ListTile(
            leading: Icon(
              starred ? Icons.star_rounded : Icons.star_outline_rounded,
            ),
            title: Text(
              starred
                  ? l10n.libraryMenuFavouriteRemove
                  : l10n.libraryMenuFavouriteAdd,
            ),
            onTap: () => Navigator.of(context).pop(_Action.favourite),
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: Text(l10n.libraryMenuDelete),
            onTap: () => Navigator.of(context).pop(_Action.delete),
          ),
        ],
      ),
    ),
  );
  if (!context.mounted) return;
  switch (action) {
    case _Action.resume:
      await resumeFrom(context, ref, now);
    case _Action.rename:
      await renameItem(context, ref, now);
    case _Action.favourite:
      await toggleFavourite(context, ref, now);
    case _Action.delete:
      await deleteItem(context, ref, now);
    case null:
      break;
  }
}

/// The rename dialog; the new name is saved, or "Couldn't save the change."
Future<void> renameItem(
  BuildContext context,
  WidgetRef ref,
  LibraryItem item,
) async {
  final name = await showDialog<String>(
    context: context,
    builder: (_) => _RenameDialog(item.title),
  );
  if (name == null || !context.mounted) return;
  final saved = await ref.read(libraryProvider.notifier).rename(item.id, name);
  if (!saved && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).librarySaveFailed)),
    );
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog(this.title);

  final String title;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _text =
      TextEditingController(text: _cut(widget.title))
        ..selection = TextSelection(
          baseOffset: 0,
          extentOffset: _cut(widget.title).length,
        );
  bool _empty = false;

  /// A title longer than the limit (a long file name) starts cut to it.
  static String _cut(String s) => s.characters.length > maxTitleLength
      ? s.characters.take(maxTitleLength).toString()
      : s;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final name = _text.text.trim();
    if (name.isEmpty) {
      setState(() => _empty = true);
      return;
    }
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.libraryRenameTitle),
      content: TextField(
        controller: _text,
        autofocus: true,
        // A long name wraps, so all of it shows.
        minLines: 1,
        maxLines: 3,
        // One line of text: Enter saves rather than adding a line.
        keyboardType: TextInputType.text,
        maxLength: maxTitleLength,
        maxLengthEnforcement: MaxLengthEnforcement.enforced,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _save(),
        onChanged: (_) {
          if (_empty) setState(() => _empty = false);
        },
        decoration: InputDecoration(
          labelText: l10n.libraryRenameField,
          floatingLabelStyle: Theme.of(context).textTheme.labelLarge,
          errorText: _empty ? l10n.libraryRenameEmpty : null,
          // As ST-11's page field: the outline needs 3:1 against the
          // dialog (WCAG 1.4.11).
          border: const OutlineInputBorder(),
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(color: context.colors.textSecondary),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancelButton),
        ),
        TextButton(onPressed: _save, child: Text(l10n.libraryRenameSave)),
      ],
    );
  }
}

/// Stars or unstars [item] at once, with a short message and no undo:
/// doing it again undoes it (spec 4.5.3).
Future<void> toggleFavourite(
  BuildContext context,
  WidgetRef ref,
  LibraryItem item,
) async {
  final on = !item.info.favourite;
  final saved = await ref
      .read(libraryProvider.notifier)
      .setFavourite(item.id, on);
  if (!context.mounted) return;
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        !saved
            ? l10n.librarySaveFailed
            : on
            ? l10n.libraryFavouriteAdded
            : l10n.libraryFavouriteRemoved,
      ),
    ),
  );
}

/// Asks first, then removes [item] and all its files (spec 4.5.4). The
/// open document closes and its reading stops.
Future<void> deleteItem(
  BuildContext context,
  WidgetRef ref,
  LibraryItem item,
) async {
  final l10n = AppLocalizations.of(context);
  final yes = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.libraryDeleteTitle(item.title)),
      content: Text(l10n.libraryDeleteBody),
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
  if (yes ?? false) await ref.read(libraryProvider.notifier).delete(item.id);
}
