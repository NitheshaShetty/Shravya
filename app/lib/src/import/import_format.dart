// How a picked file is described on screen (plan 4.5).
import '../../l10n/app_localizations.dart';
import 'quick_check.dart';

const _kb = 1024;
const _mb = 1024 * 1024;

/// "512 KB", "2.4 MB" (one decimal under 10 MB), "50 MB".
String formatSize(AppLocalizations l, int bytes) {
  final kb = (bytes / _kb).round();
  if (bytes < _mb && kb < 1024) {
    return l.sizeKb('${bytes == 0 ? 0 : (kb < 1 ? 1 : kb)}');
  }
  final mb = bytes / _mb;
  final digits = mb < 9.95 ? 1 : 0;
  return l.sizeMb(mb.toStringAsFixed(digits));
}

/// "PDF", "Word document", "Text file".
String typeLabel(AppLocalizations l, DocType type) => switch (type) {
  DocType.pdf => l.docTypePdf,
  DocType.docx => l.docTypeDocx,
  DocType.txt => l.docTypeTxt,
};

/// The badge on the file card: "PDF", "DOCX", "TXT".
String typeBadge(AppLocalizations l, DocType type) => switch (type) {
  DocType.pdf => l.homeChipPdf,
  DocType.docx => l.homeChipDocx,
  DocType.txt => l.homeChipTxt,
};

const _ellipsis = '…';

/// Shortens [name] in the middle until [fits] says yes, keeping the start,
/// the last few letters and the extension ("Annual repo…t 2024.pdf").
String middleEllipsis(String name, bool Function(String) fits) {
  if (fits(name)) return name;
  final chars = name.runes.toList();
  final dot = name.lastIndexOf('.');
  // Keep the extension and up to 3 letters before it.
  final extLen = dot > 0 && name.length - dot <= 6
      ? name.substring(dot).runes.length
      : 0;
  final tailLen = extLen + 3 < chars.length ? extLen + 3 : extLen;
  final tail = String.fromCharCodes(chars.sublist(chars.length - tailLen));
  final maxHead = chars.length - tailLen - 1;
  String make(int n) => '${String.fromCharCodes(chars.take(n))}$_ellipsis$tail';
  // The longest start that fits.
  var lo = 0;
  var hi = maxHead < 0 ? 0 : maxHead;
  while (lo < hi) {
    final mid = (lo + hi + 1) ~/ 2;
    if (fits(make(mid))) {
      lo = mid;
    } else {
      hi = mid - 1;
    }
  }
  return make(lo);
}
