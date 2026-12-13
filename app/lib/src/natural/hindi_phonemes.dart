// Hindi text to Kokoro's sound symbols (ST-29 spec 4.5, plan 3.5).
//
// Kokoro was trained on espeak-ng's Hindi sounds. espeak-ng is GPL, so
// Shravya does this step itself, with the usual rules for Hindi spelling:
// - letters to sounds (Kokoro has no "ɦ": "h" stands in);
// - the silent "a": the inherent vowel is dropped at the end of a word
//   and in the middle where the word reads V C _ C V (right to left),
//   but not next to a syllable with anusvara;
// - espeak-ng's symbols, as Kokoro learned them: ɾ, c, ɟ, ʂ, "ʌ" for a
//   stressed "a", "r." for ड़; the "a" after ह stays (रहता: ɾʌhətaː);
// - nasal sounds: chandrabindu nasalises the vowel; anusvara becomes the
//   nasal of the next stop (संत: n, अंक: ŋ) or nasalises the vowel;
// - stress on the last heavy syllable (a final one only when closed),
//   else the first, marked before its vowel as espeak-ng does;
// - numbers to Hindi words; English words from Kokoro's English list.
import 'package:flutter/foundation.dart' show visibleForTesting;

/// Turns text into Kokoro sound strings, one per sentence.
class HindiPhonemes {
  /// [english] looks up a lower-case English word, returning its sounds
  /// (or null). [symbols], when given, is Kokoro's symbol set: anything
  /// else is dropped.
  HindiPhonemes({this.english, this.symbols});

  final String? Function(String word)? english;
  final Set<String>? symbols;

  /// The sounds of [text], one string per sentence; empty sentences are
  /// left out.
  List<String> sentences(String text) {
    final out = <String>[];
    final b = StringBuffer();
    void flush() {
      final s = _tidy(b.toString());
      b.clear();
      if (s.replaceAll(RegExp(r'[\s.,;:!?…—"“”()]'), '').isNotEmpty) {
        out.add(s);
      }
    }

    for (final t in _tokens(_prepare(text))) {
      switch (t) {
        case _Word(:final text):
          b.write(word(text));
        case _Latin(:final text):
          b.write(_english(text));
        case _Number(:final text):
          b.write(number(text));
        case _Space():
          b.write(' ');
        case _Mark(:final text):
          final end = text == '.' || text == '?' || text == '!';
          b.write(text);
          if (end) flush();
      }
    }
    flush();
    return out;
  }

  String _tidy(String s) {
    var r = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    r = r.replaceAllMapped(RegExp(r' ([.,;:!?…])'), (m) => m[1]!);
    final keep = symbols;
    if (keep == null) return r;
    return [
      for (final c in r.runes.map(String.fromCharCode))
        if (c == ' ' || keep.contains(c)) c,
    ].join();
  }

  String _english(String w) {
    final look = english;
    final lower = w.toLowerCase();
    final found = look?.call(lower);
    if (found != null) return found;
    // Not in the list: spell it, letter by letter.
    final letters = [
      for (final c in lower.split(''))
        if (RegExp('[a-z]').hasMatch(c)) look?.call(c),
    ].whereType<String>();
    return letters.join(' ');
  }

  /// The sounds of one Devanagari word.
  @visibleForTesting
  String word(String w) {
    final segs = _segments(_prepare(w));
    if (segs.isEmpty) return '';
    _dropSchwas(segs);
    _ayAtEnd(segs);
    final stressed = _unstressed.contains(w) ? -1 : _stress(segs);
    final b = StringBuffer();
    var syllable = 0;
    String? carried; // The next consonant as the doubling wrote it.
    for (var i = 0; i < segs.length; i++) {
      final s = segs[i];
      final next = i + 1 < segs.length ? segs[i + 1] : null;
      if (s.consonant case final c?) {
        final own = carried;
        carried = null;
        if (own != null) {
          b.write(own);
        } else if (s.joined && next?.consonant != null) {
          final (now, then) = _doubled(c, next!.consonant!);
          b.write(now);
          carried = then;
        } else {
          b.write(c);
        }
      }
      final v = s.vowel;
      if (v == null) continue;
      final stress = syllable == stressed;
      syllable++;
      var vowel = v;
      // ऋ's "ɾ" belongs before the stress mark.
      if (stress && vowel.startsWith('ɾ')) {
        b.write('ɾ');
        vowel = vowel.substring(1);
      }
      if (stress) b.write('ˈ');
      // espeak's "ʌ": a stressed "a", and अ starting a word.
      if (vowel == 'ə' && (stress || (i == 0 && s.consonant == null))) {
        vowel = 'ʌ';
      }
      // A long ई ends a word short (बोली: boːli).
      final last = i == segs.length - 1;
      if (last && vowel == 'iː' && s.nasal == _Nasal.none) vowel = 'i';
      final nasal = switch (s.nasal) {
        _Nasal.none => null,
        _Nasal.vowel => '',
        // After a short "a" it is the next consonant's nasal (संत, संस्कृति);
        // after any other vowel it nasalises it (हिंदी, सैंतालीस).
        _Nasal.anusvara =>
          vowel == 'ə' || vowel == 'ʌ'
              ? _homorganic(next?.consonant) ?? ''
              : '',
      };
      if (nasal == '') {
        b.write(_nasalise(vowel));
      } else {
        b.write(vowel);
        if (nasal != null) b.write(nasal);
      }
    }
    return b.toString();
  }

  /// Hindi words for a number written in digits ("42", "३.५", "1,947").
  @visibleForTesting
  String number(String digits) {
    var d = digits.split('').map((c) {
      final i = _devDigits.indexOf(c);
      return i >= 0 ? '$i' : c;
    }).join();
    d = d.replaceAll(',', '');
    final parts = d.split('.');
    final whole = parts[0];
    final words = <String>[];
    if (whole.length > 9 || (whole.length > 1 && whole.startsWith('0'))) {
      for (final c in whole.split('')) {
        words.add(_ones[int.parse(c)]);
      }
    } else if (whole.isNotEmpty) {
      words.addAll(_hindiNumber(int.parse(whole)));
    }
    if (parts.length > 1 && parts[1].isNotEmpty) {
      words.add('दशमलव');
      for (final c in parts[1].split('')) {
        words.add(_ones[int.parse(c)]);
      }
    }
    return words.map(word).join(' ');
  }
}

// ------------------------------------------------------------- numbers ---

const _devDigits = '०१२३४५६७८९';

/// 0 to 99: Hindi number words are not regular.
const _ones = [
  'शून्य', 'एक', 'दो', 'तीन', 'चार', 'पाँच', 'छह', 'सात', 'आठ', 'नौ', //
  'दस',
  'ग्यारह',
  'बारह',
  'तेरह',
  'चौदह',
  'पंद्रह',
  'सोलह',
  'सत्रह',
  'अठारह',
  'उन्नीस',
  'बीस',
  'इक्कीस',
  'बाईस',
  'तेईस',
  'चौबीस',
  'पच्चीस',
  'छब्बीस',
  'सत्ताईस',
  'अट्ठाईस',
  'उनतीस',
  'तीस',
  'इकतीस',
  'बत्तीस',
  'तैंतीस',
  'चौंतीस',
  'पैंतीस',
  'छत्तीस',
  'सैंतीस',
  'अड़तीस',
  'उनतालीस',
  'चालीस',
  'इकतालीस',
  'बयालीस',
  'तैंतालीस',
  'चवालीस',
  'पैंतालीस',
  'छियालीस',
  'सैंतालीस',
  'अड़तालीस',
  'उनचास',
  'पचास',
  'इक्यावन',
  'बावन',
  'तिरपन',
  'चौवन',
  'पचपन',
  'छप्पन',
  'सत्तावन',
  'अट्ठावन',
  'उनसठ',
  'साठ',
  'इकसठ',
  'बासठ',
  'तिरसठ',
  'चौंसठ',
  'पैंसठ',
  'छियासठ',
  'सड़सठ',
  'अड़सठ',
  'उनहत्तर',
  'सत्तर',
  'इकहत्तर',
  'बहत्तर',
  'तिहत्तर',
  'चौहत्तर',
  'पचहत्तर',
  'छिहत्तर',
  'सतहत्तर',
  'अठहत्तर',
  'उन्यासी',
  'अस्सी',
  'इक्यासी',
  'बयासी',
  'तिरासी',
  'चौरासी',
  'पचासी',
  'छियासी',
  'सत्तासी',
  'अट्ठासी',
  'नवासी',
  'नब्बे',
  'इक्यानबे',
  'बानबे',
  'तिरानबे',
  'चौरानबे',
  'पचानबे',
  'छियानबे',
  'सत्तानबे',
  'अट्ठानबे',
  'निन्यानबे',
];

/// The Indian way: करोड़ (10⁷), लाख (10⁵), हज़ार (10³), सौ (10²).
List<String> _hindiNumber(int n) {
  if (n < 100) return [_ones[n]];
  final out = <String>[];
  for (final (size, name) in [
    (10000000, 'करोड़'),
    (100000, 'लाख'),
    (1000, 'हज़ार'),
    (100, 'सौ'),
  ]) {
    if (n >= size) {
      out
        ..addAll(_hindiNumber(n ~/ size))
        ..add(name);
      n %= size;
    }
  }
  if (n > 0) out.add(_ones[n]);
  return out;
}

// ------------------------------------------------------------ tokens ---

sealed class _Token {
  const _Token();
}

final class _Word extends _Token {
  const _Word(this.text);
  final String text;
}

final class _Latin extends _Token {
  const _Latin(this.text);
  final String text;
}

final class _Number extends _Token {
  const _Number(this.text);
  final String text;
}

final class _Space extends _Token {
  const _Space();
}

final class _Mark extends _Token {
  const _Mark(this.text);
  final String text;
}

/// Joined forms that read differently from their letters.
String _prepare(String text) => text
    .replaceAll('ज्ञ', 'ग्य')
    .replaceAll('क्ष', 'क्श')
    .replaceAll('‌', '')
    .replaceAll('‍', '');

bool _isDevLetter(int c) =>
    c >= 0x0900 &&
    c <= 0x097F &&
    c != 0x0964 &&
    c != 0x0965 &&
    !(c >= 0x0966 && c <= 0x096F) &&
    c != 0x0970;

bool _isDigit(int c) =>
    (c >= 0x30 && c <= 0x39) || (c >= 0x0966 && c <= 0x096F);

bool _isLatin(int c) => (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A);

const _marks = {
  '।': '.',
  '॥': '.',
  '.': '.',
  '?': '?',
  '!': '!',
  ',': ',',
  ';': ';',
  ':': ':',
  '…': '…',
  '—': '—',
  '–': '—',
  '"': '"',
  '“': '“',
  '”': '”',
  '(': '(',
  ')': ')',
};

Iterable<_Token> _tokens(String text) sync* {
  final r = text.runes.toList();
  var i = 0;
  while (i < r.length) {
    final c = r[i];
    var j = i + 1;
    if (_isDevLetter(c)) {
      while (j < r.length && _isDevLetter(r[j])) {
        j++;
      }
      yield _Word(String.fromCharCodes(r.sublist(i, j)));
    } else if (_isLatin(c)) {
      while (j < r.length &&
          (_isLatin(r[j]) ||
              (r[j] == 0x27 && j + 1 < r.length && _isLatin(r[j + 1])))) {
        j++;
      }
      yield _Latin(String.fromCharCodes(r.sublist(i, j)));
    } else if (_isDigit(c)) {
      while (j < r.length &&
          (_isDigit(r[j]) ||
              ((r[j] == 0x2E || r[j] == 0x2C) &&
                  j + 1 < r.length &&
                  _isDigit(r[j + 1])))) {
        j++;
      }
      yield _Number(String.fromCharCodes(r.sublist(i, j)));
    } else {
      final ch = String.fromCharCode(c);
      final m = _marks[ch];
      if (m != null) {
        yield _Mark(m);
      } else {
        yield const _Space();
      }
    }
    i = j;
  }
}

// ---------------------------------------------------------- segments ---

enum _Nasal { none, vowel, anusvara }

class _Seg {
  _Seg(
    this.consonant,
    this.vowel, {
    this.inherent = false,
    this.joined = false,
  });
  final String? consonant;

  /// Joined to the next consonant by a virama.
  final bool joined;
  String? vowel;
  bool inherent;
  _Nasal nasal = _Nasal.none;
}

const _consonants = {
  'क': 'k', 'ख': 'kʰ', 'ग': 'ɡ', 'घ': 'ɡʰ', 'ङ': 'ŋ', //
  'च': 'c', 'छ': 'cʰ', 'ज': 'ɟ', 'झ': 'ɟʰ', 'ञ': 'ɲ',
  'ट': 'ʈ', 'ठ': 'ʈʰ', 'ड': 'ɖ', 'ढ': 'ɖʰ', 'ण': 'ɳ',
  'त': 't', 'थ': 'tʰ', 'द': 'd', 'ध': 'dʰ', 'न': 'n',
  'प': 'p', 'फ': 'pʰ', 'ब': 'b', 'भ': 'bʰ', 'म': 'm',
  'य': 'j', 'र': 'ɾ', 'ल': 'l', 'व': 'ʋ', 'ळ': 'ɭ',
  'श': 'ʃ', 'ष': 'ʂ', 'स': 's', 'ह': 'h',
  // Letters with a nukta, written as one character.
  'क़': 'q', 'ख़': 'x', 'ग़': 'ɣ', 'ज़': 'z', 'ड़': 'r.', 'ढ़': 'r.h',
  'फ़': 'f', 'य़': 'j',
};

/// The same consonants with the nukta written separately.
const _nukta = {
  'क': 'q',
  'ख': 'x',
  'ग': 'ɣ',
  'ज': 'z',
  'ड': 'r.',
  'ढ': 'r.h',
  'फ': 'f',
  'य': 'j',
};

const _vowels = {
  'अ': 'ə', 'आ': 'aː', 'इ': 'ɪ', 'ई': 'iː', 'उ': 'ʊ', 'ऊ': 'uː', //
  'ऋ': 'ɾɪ', 'ए': 'eː', 'ऐ': 'ɛː', 'ओ': 'oː', 'औ': 'ɔː', 'ऑ': 'ɔ',
  'ऍ': 'ɛ', 'ऎ': 'e', 'ऒ': 'o',
};

const _signs = {
  'ा': 'aː', 'ि': 'ɪ', 'ी': 'iː', 'ु': 'ʊ', 'ू': 'uː', 'ृ': 'ɾɪ', //
  'े': 'eː', 'ै': 'ɛː', 'ो': 'oː', 'ौ': 'ɔː', 'ॉ': 'ɔ', 'ॅ': 'ɛ',
  'ॆ': 'e', 'ॊ': 'o',
};

const _virama = '्';
const _nuktaSign = '़';
const _anusvara = 'ं';
const _chandrabindu = 'ँ';
const _visarga = 'ः';

List<_Seg> _segments(String w) {
  final cs = w.runes.map(String.fromCharCode).toList();
  final segs = <_Seg>[];
  var i = 0;
  while (i < cs.length) {
    final c = cs[i];
    if (_vowels[c] case final v?) {
      segs.add(_Seg(null, v));
      i++;
    } else if (_consonants[c] case final k?) {
      var sound = k;
      i++;
      if (i < cs.length && cs[i] == _nuktaSign) {
        sound = _nukta[c] ?? k;
        i++;
      }
      if (i < cs.length && _signs[cs[i]] != null) {
        segs.add(_Seg(sound, _signs[cs[i]]));
        i++;
      } else if (i < cs.length && cs[i] == _virama) {
        segs.add(_Seg(sound, null, joined: true));
        i++;
      } else {
        segs.add(_Seg(sound, 'ə', inherent: true));
      }
    } else if ((c == _anusvara || c == _chandrabindu) && segs.isNotEmpty) {
      final last = segs.last;
      if (last.vowel != null) {
        last.nasal = c == _anusvara ? _Nasal.anusvara : _Nasal.vowel;
        last.inherent = false;
      }
      i++;
    } else if (c == _visarga) {
      segs.add(_Seg('h', null));
      i++;
    } else {
      i++; // Avagraha, stray signs.
    }
  }
  return segs;
}

/// The silent "a" (schwa deletion).
void _dropSchwas(List<_Seg> segs) {
  final n = segs.length;
  if (n < 2) return;
  // At the end of a word, unless the word ends in a joined consonant and
  // y, r, l or v (मित्र, वाक्य: "mɪtrə").
  final last = segs[n - 1];
  if (last.inherent) {
    final joined = segs[n - 2].vowel == null && segs[n - 2].consonant != null;
    if (!(joined && const {'j', 'ɾ', 'l'}.contains(last.consonant))) {
      last.vowel = null;
    }
  }
  // In the middle: V C _ C V, right to left.
  for (var i = n - 2; i >= 1; i--) {
    final s = segs[i];
    if (!s.inherent || s.vowel == null || s.consonant == null) continue;
    // The "a" after ह, ढ़ stays (रहता: ɾʌhətaː), as espeak-ng has it.
    if (s.consonant!.endsWith('h')) continue;
    // So does one next to a syllable with anusvara (जनसंख्या, अंतरिक्ष).
    if (segs[i - 1].nasal == _Nasal.anusvara ||
        segs[i + 1].nasal == _Nasal.anusvara) {
      continue;
    }
    final before = segs[i - 1].vowel != null;
    final next = segs[i + 1];
    final after = next.consonant != null && next.vowel != null;
    if (before && after) s.vowel = null;
  }
}

/// "ə" before a final य sounds "ɛ" (समय: sʌmɛj).
void _ayAtEnd(List<_Seg> segs) {
  final n = segs.length;
  if (n < 2) return;
  final last = segs[n - 1];
  final before = segs[n - 2];
  if (last.consonant == 'j' &&
      last.vowel == null &&
      before.vowel == 'ə' &&
      before.nasal == _Nasal.none) {
    before.vowel = 'ɛ';
  }
}

/// A consonant joined to [next], and how [next] is then written, as
/// espeak-ng has them: the same stop twice is held (बच्चे: cː); a stop
/// before its own breathy sound: अच्छा cʰcʰ, श्रद्धा dʰː; a voiceless stop
/// before य is held (क्या: kːj); र before व, य, ण is "r" (पूर्व).
(String, String?) _doubled(String c, String next) {
  const stops = {'k', 'ɡ', 'c', 'ɟ', 'ʈ', 'ɖ', 't', 'd', 'p', 'b'};
  if (c == 'ɾ') return (const {'ʋ', 'j', 'ɳ'}.contains(next) ? 'r' : c, null);
  if (!stops.contains(c)) return (c, null);
  if (next == c) return ('$cː', '');
  if (next == '$cʰ') {
    return c == 'c' || c == 'ʈ' ? ('$cʰ', null) : ('', '$cʰː');
  }
  if (next == 'j' && const {'k', 't', 'p', 'ʈ'}.contains(c)) {
    return ('$cː', null);
  }
  return (c, null);
}

/// Which syllable (counted by vowels) has the stress, or -1 for none:
/// the last heavy one (a long vowel, or a short one closed by a
/// consonant); the last syllable counts only when closed, and its last
/// consonant doesn't count. No heavy syllable: the first (as espeak-ng).
int _stress(List<_Seg> segs) {
  final weights = <int>[];
  for (var i = 0; i < segs.length; i++) {
    final v = segs[i].vowel;
    if (v == null) continue;
    var w = v.endsWith('ː') ? 2 : 1;
    // Consonants without a vowel after this one close the syllable; the
    // one before the next vowel starts the next syllable.
    var j = i + 1;
    var coda = 0;
    while (j < segs.length && segs[j].vowel == null) {
      coda++;
      j++;
    }
    final last = j >= segs.length;
    if (segs[i].nasal == _Nasal.anusvara && v == 'ə') w++;
    w += coda;
    if (last) w = coda == 0 ? 0 : w - 1;
    weights.add(w);
  }
  if (weights.isEmpty) return -1;
  if (weights.length == 1) return 0;
  for (var i = weights.length - 1; i >= 0; i--) {
    if (weights[i] >= 2) return i;
  }
  return 0;
}

/// Short words read without stress, as espeak does.
const _unstressed = {
  'का', 'की', 'के', 'को', 'से', 'में', 'पर', 'है', 'हैं', 'था', 'थी', //
  'थे', 'ने', 'तो', 'भी', 'ही', 'न', 'व',
};

/// The nasal made where [next] is made (after a short vowel); null when
/// [next] is not a stop.
String? _homorganic(String? next) {
  if (next == null) return null;
  final c = next.replaceAll('ʰ', '');
  return switch (c) {
    'k' || 'ɡ' || 'q' || 'x' || 'ɣ' => 'ŋ',
    'c' || 'ɟ' => 'ɲ',
    'ʈ' || 'ɖ' => 'ɳ',
    't' || 'd' || 'n' || 's' || 'ʃ' || 'ʂ' || 'h' => 'n',
    'p' || 'b' || 'm' => 'm',
    _ => null,
  };
}

/// A nasal vowel: the tilde goes after the vowel letter. Long nasal
/// vowels are short, but "ẽː" (as espeak-ng has them).
String _nasalise(String v) {
  const tilde = '̃';
  if (v == 'eː') return 'e$tildeː';
  var base = v.endsWith('ː') ? v.substring(0, v.length - 1) : v;
  base = switch (base) {
    'ɪ' => 'i',
    'ʊ' => 'u',
    _ => base,
  };
  return '$base$tilde';
}
