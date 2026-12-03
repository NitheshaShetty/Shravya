// Paste text (spec 4.6): a large text box, Paste, and Continue.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../router.dart';
import '../theme/tokens.dart';
import 'import_controller.dart';

class PasteScreen extends ConsumerStatefulWidget {
  const PasteScreen({super.key});

  @override
  ConsumerState<PasteScreen> createState() => _PasteScreenState();
}

class _PasteScreenState extends ConsumerState<PasteScreen> {
  final _text = TextEditingController();
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _text.addListener(() {
      final has = _text.text.trim().isNotEmpty;
      if (has != _hasText) setState(() => _hasText = has);
    });
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final l10n = AppLocalizations.of(context);
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final pasted = data?.text ?? '';
    if (!mounted) return;
    if (pasted.trim().isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.pasteNothing)));
      return;
    }
    // Put it where the cursor is, replacing any selection.
    final v = _text.value;
    final sel = v.selection.isValid
        ? v.selection
        : TextSelection.collapsed(offset: v.text.length);
    _text.value = TextEditingValue(
      text: v.text.replaceRange(sel.start, sel.end, pasted),
      selection: TextSelection.collapsed(offset: sel.start + pasted.length),
    );
  }

  void _continue() {
    final l10n = AppLocalizations.of(context);
    ref
        .read(importControllerProvider.notifier)
        .pasteText(_text.text, fallbackTitle: l10n.pastedDefaultTitle);
    context.go(Routes.import);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.pasteTitle)),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            ShravyaSpace.screen,
            ShravyaSpace.s,
            ShravyaSpace.screen,
            ShravyaSpace.l,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: TextField(
                  controller: _text,
                  expands: true,
                  maxLines: null,
                  textAlignVertical: TextAlignVertical.top,
                  keyboardType: TextInputType.multiline,
                  decoration: InputDecoration(
                    labelText: l10n.pasteFieldLabel,
                    hintText: l10n.pasteHint,
                    alignLabelWithHint: true,
                    filled: true,
                    fillColor: colors.card,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(ShravyaRadii.medium),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: ShravyaSpace.l),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _paste,
                      child: Text(l10n.pasteButton),
                    ),
                  ),
                  if (_hasText) ...[
                    const SizedBox(width: ShravyaSpace.s),
                    Expanded(
                      child: FilledButton(
                        onPressed: _continue,
                        child: Text(l10n.continueButton),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
