// An item's menu on the Library tab (ST-18 spec 4.5, plan 3.6), from More
// or a long press, and the rename dialog.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'library.dart';
import 'library_store.dart';

/// The longest name a rename keeps (spec 4.5.2).
const maxTitleLength = 120;

enum _Action { rename }

Future<void> showItemMenu(
  BuildContext context,
  WidgetRef ref,
  LibraryItem item,
) async {
  final l10n = AppLocalizations.of(context);
  final action = await showModalBottomSheet<_Action>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: Text(l10n.libraryMenuRename),
            onTap: () => Navigator.of(context).pop(_Action.rename),
          ),
        ],
      ),
    ),
  );
  if (!context.mounted) return;
  switch (action) {
    case _Action.rename:
      await renameItem(context, ref, item);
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
        maxLength: maxTitleLength,
        maxLengthEnforcement: MaxLengthEnforcement.enforced,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _save(),
        onChanged: (_) {
          if (_empty) setState(() => _empty = false);
        },
        decoration: InputDecoration(
          labelText: l10n.libraryRenameField,
          errorText: _empty ? l10n.libraryRenameEmpty : null,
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
