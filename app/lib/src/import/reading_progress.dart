// The progress while a document is read (ST-20 spec 4.2, plan 3.3): one
// line and a bar, on the import screen and on the Library's Processing card.
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'import_state.dart';
import 'quick_check.dart';

/// The line the person sees: "Preparing document...", "Reading page 12 of
/// 120", or "Reading..." for text, whose page total is only an estimate.
String readingLine(AppLocalizations l10n, ImportReading r) {
  if (r.pageCount == 0) return l10n.importPreparing;
  if (r.info.type == DocType.txt) return l10n.importReadingText;
  return l10n.importReadingPage(r.page, r.pageCount);
}

/// How far, 0 to 1, or null before the page count is known.
double? readingShare(ImportReading r) =>
    r.pageCount == 0 ? null : (r.page / r.pageCount).clamp(0.0, 1.0);

/// What a screen reader hears; it changes only at each quarter (spec
/// 4.2.4): "Reading...", then "Reading, 25 percent", 50 and 75.
String readingSpoken(AppLocalizations l10n, ImportReading r) {
  final share = readingShare(r);
  final quarter = share == null ? 0 : (share * 4).floor().clamp(0, 3);
  return quarter == 0
      ? l10n.importReadingText
      : l10n.importReadingPercent(quarter * 25);
}

class ReadingProgress extends StatelessWidget {
  const ReadingProgress(this.reading, {super.key, this.barFirst = false});

  final ImportReading reading;

  /// The Library card puts the bar above the line; the import screen puts
  /// the line first.
  final bool barFirst;

  static const double barHeight = 4;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final line = Text(
      readingLine(l10n, reading),
      style: barFirst ? text.bodySmall : text.bodyLarge,
    );
    final bar = ClipRRect(
      borderRadius: BorderRadius.circular(barHeight / 2),
      child: LinearProgressIndicator(
        value: readingShare(reading),
        minHeight: barHeight,
        color: colors.highlight,
        backgroundColor: colors.border,
      ),
    );
    const gap = SizedBox(height: ShravyaSpace.m);
    return Stack(
      children: [
        // Spoken at most five times, not on every page.
        Positioned.fill(
          child: Semantics(
            liveRegion: true,
            label: readingSpoken(l10n, reading),
            child: const SizedBox.expand(),
          ),
        ),
        ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: barFirst ? [bar, gap, line] : [line, gap, bar],
          ),
        ),
      ],
    );
  }
}
