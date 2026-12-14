// Numbers said as words for the RASA voices, from CLDR's rules (ST-29 D2).
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/natural/catalog.dart';
import 'package:shravya/src/natural/number_rules.dart';
import 'package:shravya/src/natural/spell_numbers.dart';

void main() {
  test('Tamil', () {
    expect(spellNumbers('பகுதி 17', 'ta'), 'பகுதி பதினேழு');
    expect(spellNumbers('21', 'ta'), 'இருபத்து ஒன்று');
    expect(spellNumbers('1947', 'ta'),
        'ஆயிரத்து தொள்ளாயிரத்து நாற்பத்து ஏழு');
    expect(spellNumbers('2000', 'ta'), 'இரண்டாயிரம்');
    expect(spellNumbers('1,00,000', 'ta'), 'ஒரு லட்சம்');
    expect(spellNumbers('3.5', 'ta'), 'மூன்று புள்ளி ஐந்து');
  });

  test('the other RASA languages', () {
    expect(spellNumbers('21', 'kn'), 'ಇಪ್ಪತ್ತೊಂದು');
    expect(spellNumbers('17', 'te'), 'పదిహేడు');
    expect(spellNumbers('2000', 'ml'), 'രണ്ടായിരം');
    expect(spellNumbers('21', 'mr'), 'एकवीस');
    expect(spellNumbers('100', 'pa'), 'ਇੱਕ ਸੌ');
    expect(spellNumbers('45', 'bn'), 'পঁয়তাল্লিশ');
  });

  test("the language's own digits, as ASCII ones", () {
    expect(spellNumbers('௧௭', 'ta'), spellNumbers('17', 'ta'));
    expect(spellNumbers('೨೧', 'kn'), spellNumbers('21', 'kn'));
    expect(spellNumbers('১৯৪৭', 'bn'), spellNumbers('1947', 'bn'));
  });

  test('long numbers and a leading zero: digit by digit', () {
    expect(spellNumbers('0471', 'ta'), 'பூஜ்யம் நான்கு ஏழு ஒன்று');
    expect(spellNumbers('9876543210', 'mr').split(' '), hasLength(10));
  });

  test('a language without rules is left as it is', () {
    expect(spellNumbers('page 17', 'xx'), 'page 17');
  });

  test('every language of the RASA pack has rules', () {
    final rasa = naturalVoices
        .where((v) => v.pack.id == 'rasa-1')
        .map((v) => v.locale.split('-').first)
        .toSet();
    expect(rasa, isNotEmpty);
    for (final l in rasa) {
      expect(numberRules.containsKey(l), isTrue, reason: l);
    }
  });

  test('0 to 100 000 make words in every language, no digits left', () {
    final digit = RegExp('[0-9]');
    for (final l in numberRules.keys) {
      for (var n = 0; n <= 100000; n += n < 1000 ? 1 : 97) {
        final w = spellNumbers('$n', l);
        expect(w, isNot(contains(digit)), reason: '$l $n');
        expect(w.trim(), isNotEmpty, reason: '$l $n');
      }
    }
  });
}
