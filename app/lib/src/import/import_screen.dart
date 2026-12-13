// The import screen (spec 4.3, 4.5; plan 4.5): the picked file, the result
// of the checks or of reading, and what the user can do next.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../router.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'import_controller.dart';
import 'import_format.dart';
import 'import_message.dart';
import 'import_state.dart';
import 'message_text.dart';
import 'reading_progress.dart';

/// Whether the import (or the paste screen that leads to it) is what the
/// person is looking at (ST-20 plan 3.5).
bool importInView(BuildContext context) =>
    onImportScreen(GoRouter.of(context).state.uri.path);

bool onImportScreen(String location) =>
    location == Routes.import || location == Routes.paste;

class ImportScreen extends ConsumerWidget {
  const ImportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(importControllerProvider);
    final ctrl = ref.read(importControllerProvider.notifier);

    // Dropped (Remove): back to Home. Ready: the preview takes this
    // screen's place, so Back from it goes Home (ST-10 spec 4.1). Only
    // when this screen is in view: from another tab, the shell says so
    // instead, and the person stays where they are (ST-20 plan 3.5).
    ref.listen(importControllerProvider, (_, next) {
      if (!importInView(context)) return;
      if (next is ImportIdle) context.go(Routes.home);
      if (next is ImportReady) context.go(Routes.preview);
    });

    Future<void> remove() => ctrl.remove();

    // Back: Cancel while reading, else Remove (spec 4.3, plan 4.5).
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (state is ImportReading) {
          ctrl.cancel();
        } else {
          remove();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.importTitle)),
        body: SafeArea(
          top: false,
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              ShravyaSpace.screen,
              ShravyaSpace.s,
              ShravyaSpace.screen,
              ShravyaSpace.screen,
            ),
            children: [
              if (_info(state) case final info?) ...[
                _FileCard(info),
                const SizedBox(height: ShravyaSpace.xl),
              ],
              ..._body(context, l10n, state, ctrl),
            ],
          ),
        ),
      ),
    );
  }

  static ImportInfo? _info(ImportState s) => switch (s) {
    ImportChecked(:final info) ||
    ImportReading(:final info) ||
    ImportCancelled(:final info) ||
    ImportReady(:final info) ||
    ImportProblem(:final info) => info,
    _ => null,
  };

  List<Widget> _body(
    BuildContext context,
    AppLocalizations l10n,
    ImportState state,
    ImportController ctrl,
  ) {
    const gap = SizedBox(height: ShravyaSpace.m);
    final remove = OutlinedButton(
      onPressed: ctrl.remove,
      child: Text(l10n.removeButton),
    );
    final another = FilledButton(
      onPressed: ctrl.pickFile,
      child: Text(l10n.chooseAnotherButton),
    );
    return switch (state) {
      ImportIdle() => const [],
      ImportCopying() => [_Status(l10n.openingLine, busy: true)],
      ImportChecked(problem: null) => [
        _Status(l10n.checkedLine),
        const SizedBox(height: ShravyaSpace.xl),
        FilledButton(onPressed: ctrl.read, child: Text(l10n.continueButton)),
        gap,
        remove,
      ],
      ImportChecked(:final problem?) => [
        _Message(problem),
        const SizedBox(height: ShravyaSpace.xl),
        another,
        gap,
        remove,
      ],
      // ST-20 spec 4.3: the copy is kept for Read again.
      ImportCancelled() => [
        _Status(l10n.importCancelled),
        const SizedBox(height: ShravyaSpace.xl),
        FilledButton(
          onPressed: ctrl.readAgain,
          child: Text(l10n.importReadAgain),
        ),
        gap,
        remove,
      ],
      ImportReading() => [
        ReadingProgress(state),
        const SizedBox(height: ShravyaSpace.xl),
        OutlinedButton(onPressed: ctrl.cancel, child: Text(l10n.cancelButton)),
      ],
      // Seen for one frame: the preview opens straight away (ST-10 Q5).
      // It stays when reading ended while the person was away (ST-20
      // plan 3.4), so Open is offered.
      ImportReady() => [
        _Status(l10n.importReady),
        const SizedBox(height: ShravyaSpace.xl),
        FilledButton(
          onPressed: () => context.go(Routes.preview),
          child: Text(l10n.importOpen),
        ),
      ],
      // ST-20 spec 4.4: reading the kept copy again might work.
      ImportProblem(:final message) when state.canTryAgain => [
        _Message(message),
        const SizedBox(height: ShravyaSpace.xl),
        FilledButton(
          onPressed: ctrl.tryAgain,
          child: Text(l10n.importTryAgain),
        ),
        gap,
        OutlinedButton(
          onPressed: ctrl.pickFile,
          child: Text(l10n.chooseAnotherButton),
        ),
        gap,
        remove,
      ],
      ImportProblem(:final message, :final textPages) => [
        _Message(message),
        const SizedBox(height: ShravyaSpace.xl),
        if (textPages > 0) ...[
          FilledButton(
            onPressed: ctrl.listenToTextPages,
            child: Text(l10n.listenTextPagesButton(textPages)),
          ),
          gap,
        ],
        if (textPages > 0)
          OutlinedButton(
            onPressed: ctrl.pickFile,
            child: Text(l10n.chooseAnotherButton),
          )
        else
          another,
        gap,
        remove,
      ],
    };
  }
}

/// Name, size and type, with the type badge.
class _FileCard extends StatelessWidget {
  const _FileCard(this.info);

  final ImportInfo info;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final size = formatSize(l10n, info.sizeBytes);
    final type = info.type;
    final details = type == null
        ? size
        : l10n.fileDetails(size, typeLabel(l10n, type));
    final nameStyle = text.titleMedium!;
    return Semantics(
      container: true,
      label: l10n.fileCardLabel(
        info.name,
        size,
        type == null ? '' : typeLabel(l10n, type),
      ),
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(ShravyaSpace.l),
        decoration: BoxDecoration(
          color: colors.card,
          border: Border.all(color: colors.border),
          borderRadius: BorderRadius.circular(ShravyaRadii.medium),
        ),
        child: Row(
          children: [
            Container(
              width: ShravyaSize.fileBadge,
              height: ShravyaSize.fileBadge,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.chip,
                borderRadius: BorderRadius.circular(ShravyaRadii.small),
              ),
              child: type == null
                  ? null
                  : Text(
                      typeBadge(l10n, type),
                      style: withWeight(
                        text.labelSmall!,
                        600,
                      ).copyWith(color: colors.accentText),
                    ),
            ),
            const SizedBox(width: ShravyaSpace.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(
                    builder: (context, box) {
                      final scaler = MediaQuery.textScalerOf(context);
                      bool fits(String s) {
                        final painter = TextPainter(
                          text: TextSpan(text: s, style: nameStyle),
                          textDirection: Directionality.of(context),
                          textScaler: scaler,
                          maxLines: 1,
                        )..layout(maxWidth: box.maxWidth);
                        final over = painter.didExceedMaxLines;
                        painter.dispose();
                        return !over;
                      }

                      return Text(
                        middleEllipsis(info.name, fits),
                        style: nameStyle,
                        maxLines: 1,
                        softWrap: false,
                      );
                    },
                  ),
                  const SizedBox(height: ShravyaSpace.xs),
                  Text(details, style: text.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A one-line status, read out when it changes.
class _Status extends StatelessWidget {
  const _Status(this.line, {this.busy = false});

  final String line;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      liveRegion: true,
      child: Row(
        children: [
          if (busy) ...[
            const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(width: ShravyaSpace.m),
          ],
          Expanded(child: Text(line, style: text.bodyLarge)),
        ],
      ),
    );
  }
}

/// An ST-07 style message: title, what happened, what to do.
class _Message extends StatelessWidget {
  const _Message(this.message);

  final ImportMessage message;

  @override
  Widget build(BuildContext context) {
    final t = messageText(AppLocalizations.of(context), message);
    final text = Theme.of(context).textTheme;
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(t.title, style: text.titleMedium),
          ),
          const SizedBox(height: ShravyaSpace.s),
          Text(t.body, style: text.bodyLarge),
        ],
      ),
    );
  }
}
