import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/natural/hindi_phonemes.dart';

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
  String strip(String s) => s.replaceAll('ˈ', '');

  group('letters', () {
    test('consonants and vowel signs', () {
      expect(strip(h.word('किताब')), 'kɪtaːb');
      expect(strip(h.word('कुछ')), 'kʊʧʰ');
      expect(strip(h.word('बूढ़ा')), 'buːɽʰaː');
      expect(strip(h.word('घर')), 'ɡʰər');
      expect(strip(h.word('और')), 'ɔːr');
      expect(strip(h.word('ऋषि')), 'rɪʃɪ');
    });

    test('nukta, as one character and as two', () {
      expect(strip(h.word('ज़रूर')), 'zəruːr');
      expect(strip(h.word('ज़रूर')), 'zəruːr');
      expect(strip(h.word('फ़िल्म')), 'fɪlm');
    });

    test('joined letters', () {
      expect(strip(h.word('ज्ञान')), 'ɡjaːn');
      expect(strip(h.word('क्षमा')), 'kʃəmaː');
      expect(strip(h.word('दस्तावेज़')), 'dəstaːʋeːz');
    });

    test('visarga', () {
      expect(strip(h.word('दुःख')), 'dʊhkʰ');
    });
  });

  group('the silent a', () {
    test('dropped at the end of a word', () {
      expect(strip(h.word('राम')), 'raːm');
      expect(strip(h.word('किसान')), 'kɪsaːn');
    });

    test('kept in a one-letter word', () {
      expect(strip(h.word('न')), 'nə');
    });

    test('kept after a joined consonant and y or r', () {
      expect(strip(h.word('मित्र')), 'mɪtrə');
      expect(strip(h.word('वाक्य')), 'ʋaːkjə');
    });

    test('dropped in the middle where the word reads V C _ C V', () {
      expect(strip(h.word('कमला')), 'kəmlaː');
      expect(strip(h.word('अपने')), 'əpneː');
      expect(strip(h.word('लौटते')), 'lɔːʈteː');
      expect(strip(h.word('समझना')), 'səməʤʰnaː');
    });

    test('kept before joined consonants and at the start', () {
      expect(strip(h.word('नमस्ते')), 'nəməsteː');
      expect(strip(h.word('कहानी')), 'kəhaːniː');
    });
  });

  group('ə before h', () {
    test('sounds ɛ when the h ends a syllable', () {
      expect(strip(h.word('यह')), 'jɛh');
      expect(strip(h.word('रहता')), 'rɛhtaː');
      expect(strip(h.word('सुबह')), 'sʊbɛh');
    });

    test('stays ə when a vowel follows the h', () {
      expect(strip(h.word('कहानी')), 'kəhaːniː');
    });
  });

  group('nasal sounds', () {
    test('chandrabindu nasalises the vowel', () {
      expect(strip(h.word('गाँव')), 'ɡãːʋ');
      expect(strip(h.word('हाँ')), 'hãː');
    });

    test('anusvara before a stop becomes its nasal', () {
      expect(strip(h.word('अंक')), 'əŋk');
      expect(strip(h.word('पंजाब')), 'pəɲʤaːb');
      expect(strip(h.word('ठंडा')), 'ʈʰəɳɖaː');
      expect(strip(h.word('संत')), 'sənt');
      expect(strip(h.word('चंपा')), 'ʧəmpaː');
    });

    test('anusvara after a long vowel nasalises it', () {
      expect(strip(h.word('सैंतालीस')), 'sɛ\u0303ːtaːliːs');
      expect(strip(h.word('आंख')), 'a\u0303ːkʰ');
    });

    test('anusvara elsewhere nasalises the vowel', () {
      expect(strip(h.word('में')), 'mẽː');
      expect(strip(h.word('दोनों')), 'doːnõː');
      expect(strip(h.word('संसार')), 'sə̃saːr');
    });
  });

  group('stress', () {
    test('on the heaviest syllable before the last', () {
      expect(h.word('नमस्ते'), 'nəmˈəsteː');
      expect(h.word('कहानी'), 'kəhˈaːniː');
      expect(h.word('अपने'), 'ˈəpneː');
    });

    test('on the last when the others are light', () {
      expect(h.word('किताब'), 'kɪtˈaːb');
    });

    test('one syllable', () {
      expect(h.word('घर'), 'ɡʰˈər');
    });

    test('none on short helper words', () {
      expect(h.word('के'), 'keː');
      expect(h.word('में'), 'mẽː');
    });
  });

  group('numbers', () {
    String n(String d) => strip(h.number(d));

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
      expect(n('1947'), 'eːk həzaːr nɔː sɔː sɛ̃ːtaːliːs');
      expect(n('2,50,000'), 'doː laːkʰ pəʧaːs həzaːr');
      expect(n('10000000'), 'eːk kəroːɽ');
    });

    test('decimals and long numbers digit by digit', () {
      expect(n('3.5'), 'tiːn dəʃəmləʋ pãːʧ');
      expect(n('0042'), 'ʃuːnjə ʃuːnjə ʧaːr doː');
    });
  });

  group('sentences', () {
    test('split at danda, question and exclamation marks', () {
      final s = h.sentences('नमस्ते। आप कैसे हैं? बहुत अच्छा!');
      expect(s, hasLength(3));
      expect(s[0], 'nəmˈəsteː.');
      expect(s[1], endsWith('?'));
      expect(s[2], endsWith('!'));
    });

    test('commas kept, spaces tidied', () {
      final s = h.sentences('राम ,  सीता  और लक्ष्मण।');
      expect(s.single, 'rˈaːm, sˈiːtaː ˈɔːr lˈəkʃməɳ.');
    });

    test('English words from the list, unknown ones spelled', () {
      expect(
        h.sentences('chapter 3 PDF फ़ाइल').single,
        'ʧˈæptəɹ tˈiːn pˈi dˈi ˈɛf fˈaːɪl',
      );
    });

    test('numbers inside text', () {
      expect(h.sentences('पृष्ठ 42 पर।').single, startsWith('prˈɪʃʈʰ'));
      expect(h.sentences('पृष्ठ 42 पर।').single, contains('bəjˈaːliːs'));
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

    test('the trial passage, as written by hand for A1', () {
      final s = h.sentences(
        'नमस्ते। आज हम एक नई किताब पढ़ेंगे। यह कहानी एक छोटे से गाँव की है, '
        'जहाँ एक बूढ़ा किसान अपने बेटे के साथ रहता था। हर सुबह वे दोनों खेत '
        'पर जाते थे और शाम को घर लौटते थे।',
      );
      expect(s, hasLength(4));
      expect(s[0], 'nəmˈəsteː.');
      expect(s[1], contains('kɪtˈaːb'));
      expect(s[2], contains('bˈuːɽʰaː'));
      expect(s[3], contains('lˈɔːʈteː'));
    });
  });
}
