// Hindi text to Kokoro's sound symbols (ST-29 spec 4.5, plan 3.5).
//
// Kokoro was trained on espeak-ng's Hindi sounds. espeak-ng is GPL, so
// Shravya does this step itself, with the usual rules for Hindi spelling:
// - letters to sounds (Kokoro has no "ɦ": "h" stands in);
// - the silent "a": the inherent vowel is dropped at the end of a word
//   and in the middle where the word reads V C _ C V (right to left);
// - "ə" before an "h" that ends a syllable sounds "ɛ" (यह, रहना);
// - nasal sounds: chandrabindu nasalises the vowel; anusvara becomes the
//   nasal of the next stop (संत: n, अंक: ŋ) or nasalises the vowel;
// - stress on the heaviest syllable before the last (the last only when
//   all the others are light), marked before its vowel as espeak does;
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
    _ehBeforeH(segs);
    final stressed = _unstressed.contains(w) ? -1 : _stress(segs);
    final b = StringBuffer();
    var syllable = 0;
    for (var i = 0; i < segs.length; i++) {
      final s = segs[i];
      if (s.consonant != null) b.write(s.consonant);
      final v = s.vowel;
      if (v == null) continue;
      if (syllable == stressed) {
        // ऋ's "r" belongs before the stress mark.
        if (v.startsWith('r')) b.write('r');
        b.write('ˈ');
      }
      final vowel = syllable == stressed && v.startsWith('r')
          ? v.substring(1)
          : v;
      syllable++;
      final next = i + 1 < segs.length ? segs[i + 1].consonant : null;
      final nasal = switch (s.nasal) {
        _Nasal.none => null,
        _Nasal.vowel => '',
        // After a long vowel it nasalises the vowel (सैंतालीस).
        _Nasal.anusvara => v.endsWith('ː') ? '' : _homorganic(next) ?? '',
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
String _prepare(String text) =>
    text.replaceAll('ज्ञ', 'ग्य').replaceAll('‌', '').replaceAll('‍', '');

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
  _Seg(this.consonant, this.vowel, {this.inherent = false});
  final String? consonant;
  String? vowel;
  bool inherent;
  _Nasal nasal = _Nasal.none;
}

const _consonants = {
  'क': 'k', 'ख': 'kʰ', 'ग': 'ɡ', 'घ': 'ɡʰ', 'ङ': 'ŋ', //
  'च': 'ʧ', 'छ': 'ʧʰ', 'ज': 'ʤ', 'झ': 'ʤʰ', 'ञ': 'ɲ',
  'ट': 'ʈ', 'ठ': 'ʈʰ', 'ड': 'ɖ', 'ढ': 'ɖʰ', 'ण': 'ɳ',
  'त': 't', 'थ': 'tʰ', 'द': 'd', 'ध': 'dʰ', 'न': 'n',
  'प': 'p', 'फ': 'pʰ', 'ब': 'b', 'भ': 'bʰ', 'म': 'm',
  'य': 'j', 'र': 'r', 'ल': 'l', 'व': 'ʋ', 'ळ': 'ɭ',
  'श': 'ʃ', 'ष': 'ʃ', 'स': 's', 'ह': 'h',
  // Letters with a nukta, written as one character.
  'क़': 'q', 'ख़': 'x', 'ग़': 'ɣ', 'ज़': 'z', 'ड़': 'ɽ', 'ढ़': 'ɽʰ',
  'फ़': 'f', 'य़': 'j',
};

/// The same consonants with the nukta written separately.
const _nukta = {
  'क': 'q',
  'ख': 'x',
  'ग': 'ɣ',
  'ज': 'z',
  'ड': 'ɽ',
  'ढ': 'ɽʰ',
  'फ': 'f',
  'य': 'j',
};

const _vowels = {
  'अ': 'ə', 'आ': 'aː', 'इ': 'ɪ', 'ई': 'iː', 'उ': 'ʊ', 'ऊ': 'uː', //
  'ऋ': 'rɪ', 'ए': 'eː', 'ऐ': 'ɛː', 'ओ': 'oː', 'औ': 'ɔː', 'ऑ': 'ɔ',
  'ऍ': 'ɛ', 'ऎ': 'e', 'ऒ': 'o',
};

const _signs = {
  'ा': 'aː', 'ि': 'ɪ', 'ी': 'iː', 'ु': 'ʊ', 'ू': 'uː', 'ृ': 'rɪ', //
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
        segs.add(_Seg(sound, null));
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
    if (!(joined && const {'j', 'r', 'l', 'ʋ'}.contains(last.consonant))) {
      last.vowel = null;
    }
  }
  // In the middle: V C _ C V, right to left.
  for (var i = n - 2; i >= 1; i--) {
    final s = segs[i];
    if (!s.inherent || s.vowel == null || s.consonant == null) continue;
    final before = segs[i - 1].vowel != null;
    final next = segs[i + 1];
    final after = next.consonant != null && next.vowel != null;
    if (before && after) s.vowel = null;
  }
}

/// "ə" before a syllable-final "h" sounds "ɛ" (यह: jɛh, रहता: rɛhtaː).
void _ehBeforeH(List<_Seg> segs) {
  for (var i = 0; i + 1 < segs.length; i++) {
    final s = segs[i];
    final next = segs[i + 1];
    if (s.vowel == 'ə' &&
        s.nasal == _Nasal.none &&
        next.consonant == 'h' &&
        next.vowel == null) {
      s.vowel = 'ɛ';
    }
  }
}

/// Which syllable (counted by vowels) has the stress, or -1 for none.
int _stress(List<_Seg> segs) {
  final weights = <int>[];
  for (var i = 0; i < segs.length; i++) {
    final v = segs[i].vowel;
    if (v == null) continue;
    var w = v.endsWith('ː') ? 2 : 1;
    // A consonant without a vowel right after ends this syllable.
    if (i + 1 < segs.length &&
        segs[i + 1].vowel == null &&
        (i + 2 >= segs.length || segs[i + 2].consonant != null)) {
      w++;
    }
    if (segs[i].nasal == _Nasal.anusvara &&
        !v.endsWith('ː') &&
        _homorganic(i + 1 < segs.length ? segs[i + 1].consonant : null) !=
            null) {
      w++;
    }
    weights.add(w);
  }
  if (weights.isEmpty) return -1;
  if (weights.length == 1) return 0;
  final before = weights.sublist(0, weights.length - 1);
  var best = 0;
  for (var i = 0; i < before.length; i++) {
    if (before[i] >= before[best]) best = i;
  }
  if (before[best] == 1 && weights.last > 1) return weights.length - 1;
  return best;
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
    'ʧ' || 'ʤ' => 'ɲ',
    'ʈ' || 'ɖ' => 'ɳ',
    't' || 'd' || 'n' => 'n',
    'p' || 'b' || 'm' => 'm',
    _ => null,
  };
}

/// A nasal vowel: the tilde goes after the vowel letter, before "ː".
String _nasalise(String v) =>
    v.endsWith('ː') ? '${v.substring(0, v.length - 1)}̃ː' : '$ṽ';
