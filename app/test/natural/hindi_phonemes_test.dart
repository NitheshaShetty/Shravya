import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/natural/hindi_phonemes.dart';

// The rules, one at a time. The symbols follow espeak-ng's Hindi, which
// Kokoro learned (hindi_reference_test.dart checks 200 words against it).
void main() {
  final h = HindiPhonemes(
    english: (w) => const {
      'chapter': 'ʧˈæptəɹ',
      'page': 'pˈAʤ',
      'p': 'pˈi',
      'd': 'dˈi',
      'f': 'ˈɛf',
    }[w],
  );

  /// Without stress: stress marks gone, "ʌ" (a stressed "a") as "ə".
  String plain(String s) => s.replaceAll('ˈ', '').replaceAll('ʌ', 'ə');
  String w(String word) => plain(h.word(word));

  group('letters', () {
    test('consonants and vowel signs', () {
      expect(w('किताब'), 'kɪtaːb');
      expect(w('कुछ'), 'kʊcʰ');
      expect(w('जल'), 'ɟəl');
      expect(w('झील'), 'ɟʰiːl');
      expect(w('घर'), 'ɡʰəɾ');
      expect(w('और'), 'ɔːɾ');
      expect(w('भाषा'), 'bʰaːʂaː');
      expect(w('ऋषि'), 'ɾɪʂɪ');
    });

    test('ड़ and ढ़ as espeak-ng writes them', () {
      expect(w('घोड़ा'), 'ɡʰoːr.aː');
      expect(w('पढ़ना'), 'pər.hənaː');
    });

    test('nukta, as one character and as two', () {
      expect(w('ज़रूरी'), 'zəɾuːɾi');
      expect(w('ज़रूरी'), 'zəɾuːɾi');
      expect(w('फ़िल्म'), 'fɪlm');
    });

    test('joined letters', () {
      expect(w('ज्ञान'), 'ɡjaːn');
      expect(w('क्षमा'), 'kʃəmaː');
      expect(w('दस्तावेज़'), 'dəstaːʋeːz');
    });

    test('doubled consonants', () {
      expect(w('बच्चे'), 'bəcːeː');
      expect(w('अच्छा'), 'əcʰcʰaː');
      expect(w('श्रद्धा'), 'ʃɾədʰːaː');
      expect(w('क्या'), 'kːjaː');
      expect(w('ज़िम्मेदारी'), 'zɪmmeːdaːɾi');
    });

    test('र before व, य, ण is "r"', () {
      expect(w('पूर्व'), 'puːrʋ');
      expect(w('अर्थ'), 'əɾtʰ');
    });

    test('visarga', () {
      expect(w('दुःख'), 'dʊhkʰ');
    });

    test('a long ई ends a word short', () {
      expect(w('बोली'), 'boːli');
      expect(w('धीरे'), 'dʰiːɾeː');
    });
  });

  group('the silent a', () {
    test('dropped at the end of a word', () {
      expect(w('राम'), 'ɾaːm');
      expect(w('किसान'), 'kɪsaːn');
    });

    test('kept in a one-letter word', () {
      expect(w('न'), 'nə');
    });

    test('kept after a joined consonant and y or r', () {
      expect(w('मित्र'), 'mɪtɾə');
      expect(w('वाक्य'), 'ʋaːkːjə');
    });

    test('dropped in the middle where the word reads V C _ C V', () {
      expect(w('कमला'), 'kəmlaː');
      expect(w('अपने'), 'əpneː');
      expect(w('लौटते'), 'lɔːʈteː');
      expect(w('समझना'), 'səməɟʰnaː');
    });

    test('kept before joined consonants and at the start', () {
      expect(w('नमस्ते'), 'nəməsteː');
      expect(w('कहानी'), 'kəhaːni');
    });

    test('kept after ह', () {
      expect(w('रहता'), 'ɾəhətaː');
      expect(w('मेहनत'), 'meːhənət');
    });

    test('kept next to a syllable with anusvara', () {
      expect(w('जनसंख्या'), 'ɟənəsəŋkʰjaː');
      expect(w('अंतरिक्ष'), 'əntəɾɪkʃ');
    });
  });

  group('word ends', () {
    test('अय sounds ɛj', () {
      expect(w('समय'), 'səmɛj');
      expect(w('हिमालय'), 'hɪmaːlɛj');
    });

    test('यह and सुबह keep their ə', () {
      expect(w('यह'), 'jəh');
      expect(w('सुबह'), 'sʊbəh');
    });
  });

  group('nasal sounds', () {
    test('chandrabindu nasalises the vowel, short', () {
      expect(w('हाँ'), 'ha\u0303');
      expect(w('गेहूँ'), 'ɡeːhu\u0303');
    });

    test('anusvara after a short a becomes the next sound\'s nasal', () {
      expect(w('अंक'), 'əŋk');
      expect(w('पंजाब'), 'pəɲɟaːb');
      expect(w('ठंडा'), 'ʈʰəɳɖaː');
      expect(w('संत'), 'sənt');
      expect(w('चंपा'), 'cəmpaː');
      expect(w('संस्कृति'), 'sənskɾɪtɪ');
    });

    test('anusvara after other vowels nasalises them', () {
      expect(w('हिंदी'), 'hi\u0303di');
      expect(w('सैंतालीस'), 'sɛ̃taːliːs');
      expect(w('दोनों'), 'doːno\u0303');
    });

    test('"e\u0303ː" stays long', () {
      expect(w('में'), 'me\u0303ː');
    });
  });

  group('stress', () {
    test('on the last heavy syllable, a final open one not counted', () {
      expect(h.word('नमस्ते'), 'nəmˈʌsteː');
      expect(h.word('कहानी'), 'kəhˈaːni');
      expect(h.word('पुराना'), 'pʊɾˈaːnaː');
      expect(h.word('जानकारी'), 'ɟaːnkˈaːɾi');
    });

    test('a closed last syllable counts', () {
      expect(h.word('किताब'), 'kɪtˈaːb');
      expect(h.word('पसंद'), 'pəsˈʌnd');
    });

    test('no heavy syllable: the first', () {
      expect(h.word('हवा'), 'hˈʌʋaː');
      expect(h.word('कभी'), 'kˈʌbʰi');
      expect(h.word('घर'), 'ɡʰˈʌɾ');
    });

    test('अ starting a word is ʌ', () {
      expect(h.word('अनेक'), 'ʌnˈeːk');
    });

    test('none on short helper words', () {
      expect(h.word('के'), 'keː');
      expect(h.word('में'), 'me\u0303ː');
    });
  });

  group('numbers', () {
    String n(String d) => plain(h.number(d));

    test('0 to 99 from the table', () {
      expect(n('7'), 'saːt');
      expect(n('42'), 'bəjaːliːs');
      expect(n('99'), 'nɪnjaːnbeː');
    });

    test('Devanagari digits', () {
      expect(n('४२'), n('42'));
    });

    test('hundreds, thousands, lakhs, crores', () {
      expect(n('100'), 'eːk sɔː');
      expect(n('1947'), 'eːk həzaːɾ nɔː sɔː sɛ̃taːliːs');
      expect(n('2,50,000'), 'doː laːkʰ pəcaːs həzaːɾ');
      expect(n('10000000'), 'eːk kəɾoːr.');
    });

    test('decimals and long numbers digit by digit', () {
      expect(n('3.5'), 'tiːn dəʃəmləʋ pa\u0303c');
      expect(n('0042'), 'ʃuːnjə ʃuːnjə caːɾ doː');
    });
  });

  group('sentences', () {
    test('split at danda, question and exclamation marks', () {
      final s = h.sentences('नमस्ते। आप कैसे हैं? बहुत अच्छा!');
      expect(s, hasLength(3));
      expect(s[0], 'nəmˈʌsteː.');
      expect(s[1], endsWith('?'));
      expect(s[2], endsWith('!'));
    });

    test('commas kept, spaces tidied', () {
      final s = h.sentences('राम ,  सीता  और लक्ष्मण।');
      expect(s.single, 'ɾˈaːm, sˈiːtaː ˈɔːɾ lˈʌkʃməɳ.');
    });

    test('English words from the list, unknown ones spelled', () {
      expect(
        h.sentences('chapter 3 PDF फ़ाइल').single,
        'ʧˈæptəɹ tˈiːn pˈi dˈi ˈɛf fˈaːɪl',
      );
    });

    test('numbers inside text', () {
      final s = h.sentences('पृष्ठ 42 पर।').single;
      expect(s, startsWith('pɾˈɪʂʈʰ'));
      expect(s, contains('bəjaːlˈiːs'));
    });

    test('symbols outside the set are dropped', () {
      final k = HindiPhonemes(
        symbols: 'kɪtaːbˈ.'.runes.map(String.fromCharCode).toSet(),
      );
      expect(k.sentences('किताब @#।').single, 'kɪtˈaːb.');
    });

    test('an empty or symbol-only text gives no sentences', () {
      expect(h.sentences(''), isEmpty);
      expect(h.sentences('। ॥ ...'), isEmpty);
    });

    test('a passage in four sentences', () {
      final s = h.sentences(
        'नमस्ते। आज हम एक नई किताब पढ़ेंगे। यह कहानी एक छोटे से गाँव की है, '
        'जहाँ एक बूढ़ा किसान अपने बेटे के साथ रहता था। हर सुबह वे दोनों खेत '
        'पर जाते थे और शाम को घर लौटते थे।',
      );
      expect(s, hasLength(4));
      expect(s[0], 'nəmˈʌsteː.');
      expect(s[1], contains('kɪtˈaːb'));
      expect(s[2], contains('bˈuːr.haː'));
      expect(s[3], contains('lˈɔːʈteː'));
    });
  });
}
