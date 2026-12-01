/// A small language guess for the manifest (plan 4.7): `en`, `hi` or
/// `unknown`. Looks at the first 5,000 letters only.
String detectLanguage(String sample) {
  var letters = 0;
  var devanagari = 0;
  var latin = 0;
  for (final r in sample.runes) {
    if (letters >= 5000) break;
    final isDev = r >= 0x0900 && r <= 0x097F;
    final isLatin =
        (r >= 0x41 && r <= 0x5A) ||
        (r >= 0x61 && r <= 0x7A) ||
        (r >= 0xC0 && r <= 0x24F && r != 0xD7 && r != 0xF7);
    final isOtherLetter = !isDev && !isLatin && _isLetter(r);
    if (isDev || isLatin || isOtherLetter) letters++;
    if (isDev) devanagari++;
    if (isLatin) latin++;
  }
  if (letters < 50) return 'unknown';
  if (devanagari / letters >= 0.6) return 'hi';
  if (latin / letters >= 0.6) {
    final words = RegExp(r"[a-z']+")
        .allMatches(sample.toLowerCase())
        .map((m) => m.group(0)!)
        .take(1000)
        .toList();
    if (words.isEmpty) return 'unknown';
    final hits = words.where(_englishStopwords.contains).length;
    return hits / words.length >= 0.08 ? 'en' : 'unknown';
  }
  return 'unknown';
}

/// Rough letter test for scripts other than Latin and Devanagari.
bool _isLetter(int r) {
  final s = String.fromCharCode(r);
  return s.toLowerCase() != s.toUpperCase() ||
      (r >= 0x0980 && r <= 0x0DFF) || // other Indic scripts
      (r >= 0x0600 && r <= 0x06FF) || // Arabic
      (r >= 0x4E00 && r <= 0x9FFF); // CJK
}

const _englishStopwords = {
  'the', 'of', 'and', 'to', 'in', 'is', 'it', 'that', 'for', 'on', 'with', //
  'as', 'was', 'are', 'be', 'this', 'by', 'not', 'or', 'from', 'at', 'an',
  'have', 'has', 'you', 'we', 'they', 'which', 'can', 'will', 'their', 'its',
};
