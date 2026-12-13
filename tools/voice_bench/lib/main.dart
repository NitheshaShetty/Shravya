// Voice trial (2026-12-13): natural Indian voices that run on the phone.
//
// Measures, on the phone, how fast each candidate makes speech compared with
// how long the speech lasts, its start-up time and memory, and records the
// same sentences with each voice (and with the phone's own voices) so they
// can be compared by ear.
//
// The models are not in the app. Push them with adb to
//   /sdcard/Android/data/app.shravya.voice_bench/files/models/
// (see README.md). The app runs everything on start and writes
//   files/out/*.wav, files/out/results.json and files/out/done.txt.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import 'hindi_phonemes.dart';

/// The same passage in each language, written for this trial.
const texts = {
  'hi':
      'नमस्ते। आज हम एक नई किताब पढ़ेंगे। यह कहानी एक छोटे से गाँव की है, '
      'जहाँ एक बूढ़ा किसान अपने बेटे के साथ रहता था। हर सुबह वे दोनों खेत '
      'पर जाते थे और शाम को घर लौटते थे।',
  'ta':
      'வணக்கம். இன்று நாம் ஒரு புதிய புத்தகத்தைப் படிப்போம். இது ஒரு சிறிய '
      'கிராமத்தின் கதை, அங்கே ஒரு வயதான விவசாயி தன் மகனுடன் வாழ்ந்து வந்தார். '
      'ஒவ்வொரு காலையும் இருவரும் வயலுக்குச் சென்று மாலையில் வீடு திரும்பினர்.',
  'kn':
      'ನಮಸ್ಕಾರ. ಇಂದು ನಾವು ಹೊಸ ಪುಸ್ತಕವನ್ನು ಓದೋಣ. ಇದು ಒಂದು ಸಣ್ಣ ಹಳ್ಳಿಯ ಕಥೆ, '
      'ಅಲ್ಲಿ ಒಬ್ಬ ವಯಸ್ಸಾದ ರೈತ ತನ್ನ ಮಗನೊಂದಿಗೆ ವಾಸಿಸುತ್ತಿದ್ದನು. ಪ್ರತಿದಿನ '
      'ಬೆಳಿಗ್ಗೆ ಇಬ್ಬರೂ ಹೊಲಕ್ಕೆ ಹೋಗಿ ಸಂಜೆ ಮನೆಗೆ ಮರಳುತ್ತಿದ್ದರು.',
  'en':
      'Good morning. Today we will read a new book. This story is about a '
      'small village, where an old farmer lived with his son. Every morning '
      'they went to the fields together, and came home in the evening. '
      'Chapter 3 begins on page 42.',
};

/// Threads for the models; files/threads.txt ("2,6,8") runs a threads pass.
var threads = 4;

void main() => runApp(const BenchApp());

class BenchApp extends StatefulWidget {
  const BenchApp({super.key});

  @override
  State<BenchApp> createState() => _BenchAppState();
}

class _BenchAppState extends State<BenchApp> {
  final _log = <String>[];

  void log(String line) {
    debugPrint('VOICEBENCH $line');
    setState(() => _log.add(line));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _runAll());
  }

  Future<void> _runAll() async {
    final base = (await getExternalStorageDirectory())!.path;
    final models = '$base/models';
    final out = Directory('$base/out');
    if (out.existsSync()) out.deleteSync(recursive: true);
    out.createSync(recursive: true);
    final results = <Map<String, Object?>>[];
    void save() => File(
      '${out.path}/results.json',
    ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(results));

    Future<void> step(String name, Future<List<Map<String, Object?>>> Function() run) async {
      log('$name ...');
      try {
        final r = await run();
        results.addAll(r);
        for (final x in r) {
          log(
            '${x['id']}: load ${x['loadMs']} ms, first ${x['firstMs']} ms, '
            'warm ${x['warmMs']} ms for ${x['audioSec']} s '
            '(x${x['speed']} real time), rss ${x['rssMb']} MB',
          );
        }
      } catch (e, s) {
        results.add({'id': name, 'error': '$e', 'stack': '$s'.split('\n').take(6).join(' | ')});
        log('$name FAILED: $e');
      }
      save();
    }

    // ST-29: every RASA voice Shravya offers, for the user to check.
    if (File('$base/all.txt').existsSync()) {
      final list = File('$base/all.txt').readAsStringSync().trim();
      for (final m in list == '1' ? ['model'] : list.split(',')) {
        await step('hindi $m', () => compute(hindiModelJob, [models, out.path, m]));
      }
      File('${out.path}/done.txt').writeAsStringSync('done ${DateTime.now()}\n');
      log('DONE');
      return;
    }
    // ST-29 A2: Shravya's own Hindi sounds, all 4 Hindi voices.
    if (File('$base/a2.txt').existsSync()) {
      await step('a2 kokoro', () => compute(a2KokoroJob, [models, out.path]));
      File('${out.path}/done.txt').writeAsStringSync('done ${DateTime.now()}\n');
      log('DONE');
      return;
    }
    // ST-29 A1: sherpa-onnx 2.0.4 with the voice packs (models/packs/).
    if (File('$base/a1.txt').existsSync()) {
      await step('a1 rasa', () => compute(a1RasaJob, [models, out.path]));
      await step('a1 kokoro', () => compute(a1KokoroJob, [models, out.path]));
      File('${out.path}/done.txt').writeAsStringSync('done ${DateTime.now()}\n');
      log('DONE');
      return;
    }
    final threadsFile = File('$base/threads.txt');
    if (threadsFile.existsSync()) {
      for (final n in threadsFile.readAsStringSync().trim().split(',').map(int.parse)) {
        await step('threads $n', () => compute(threadsJob, [models, out.path, '$n']));
      }
      File('${out.path}/done.txt').writeAsStringSync('done ${DateTime.now()}\n');
      log('DONE');
      return;
    }
    final kokoroFile = File('$base/kokoro_variants.txt');
    if (kokoroFile.existsSync()) {
      for (final v in kokoroFile.readAsStringSync().trim().split(',')) {
        await step('kokoro $v', () => compute(kokoroVariantJob, [models, out.path, v]));
      }
      File('${out.path}/done.txt').writeAsStringSync('done ${DateTime.now()}\n');
      log('DONE');
      return;
    }
    final variantsFile = File('$base/variants.txt');
    if (variantsFile.existsSync()) {
      for (final v in variantsFile.readAsStringSync().trim().split(',')) {
        await step('rasa $v', () => compute(variantJob, [models, out.path, v]));
      }
      File('${out.path}/done.txt').writeAsStringSync('done ${DateTime.now()}\n');
      log('DONE');
      return;
    }
    // 1. The phone's own voices, for comparison by ear (no timing).
    await step('phone voices', () => phoneVoices(out.path));
    // 2. Kokoro (Hindi voices, and an English reference).
    await step('kokoro', () => compute(kokoroJob, [models, out.path]));
    // 3. AI4Bharat RASA: Tamil and Kannada, two styles.
    await step('rasa', () => compute(rasaJob, [models, out.path]));
    // AI4Bharat Indic-TTS is measured on the PC instead (tool/indic_pc.py):
    // its ONNX Runtime package and sherpa-onnx's can't share one library,
    // and its int8 vocoder was already 5 to 7 times slower than speech on
    // the PC.
    File('${out.path}/done.txt').writeAsStringSync('done ${DateTime.now()}\n');
    log('DONE');
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      appBar: AppBar(title: const Text('Voice trial')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [for (final l in _log) Text(l, style: const TextStyle(fontSize: 12))],
      ),
    ),
  );
}

double _rssMb() => ProcessInfo.currentRss / 1e6;
double _r(double v, [int d = 2]) => double.parse(v.toStringAsFixed(d));

Map<String, Object?> _row(
  String id, int loadMs, int firstMs, int warmMs, int samples, int rate,
) {
  final sec = samples / rate;
  return {
    'id': id,
    'loadMs': loadMs,
    'firstMs': firstMs,
    'warmMs': warmMs,
    'audioSec': _r(sec),
    'speed': _r(sec / (warmMs / 1000)),
    'rssMb': _r(_rssMb(), 0),
  };
}

// ---------------------------------------------------------------- phone ---

Future<List<Map<String, Object?>>> phoneVoices(String out) async {
  final tts = FlutterTts();
  await tts.awaitSynthCompletion(true);
  final rows = <Map<String, Object?>>[];
  for (final (lang, key) in [('hi-IN', 'hi'), ('ta-IN', 'ta'), ('kn-IN', 'kn'), ('en-IN', 'en')]) {
    final ok = await tts.isLanguageAvailable(lang);
    if (ok != true) {
      rows.add({'id': 'phone_$key', 'note': '$lang not available'});
      continue;
    }
    await tts.setLanguage(lang);
    final path = '$out/phone_$key.wav';
    final sw = Stopwatch()..start();
    await tts.synthesizeToFile(texts[key]!, path, true);
    rows.add({'id': 'phone_$key', 'warmMs': sw.elapsedMilliseconds, 'file': 'phone_$key.wav'});
  }
  return rows;
}

// --------------------------------------------------------------- sherpa ---

List<Map<String, Object?>> _sherpaRun(
  sherpa.OfflineTts tts,
  int loadMs,
  String out,
  List<(String id, String text, int sid, Map<String, Object> extra)> jobs,
) {
  final rows = <Map<String, Object?>>[];
  for (final (id, text, sid, extra) in jobs) {
    final cfg = sherpa.OfflineTtsGenerationConfig(sid: sid, speed: 1.0, extra: extra);
    var sw = Stopwatch()..start();
    tts.generateWithConfig(text: text, config: cfg);
    final firstMs = sw.elapsedMilliseconds;
    sw = Stopwatch()..start();
    final audio = tts.generateWithConfig(text: text, config: cfg);
    final warmMs = sw.elapsedMilliseconds;
    sherpa.writeWave(filename: '$out/$id.wav', samples: audio.samples, sampleRate: audio.sampleRate);
    rows.add(_row(id, loadMs, firstMs, warmMs, audio.samples.length, audio.sampleRate));
  }
  return rows;
}

/// Top-level, so the background worker gets nothing but two paths.
List<Map<String, Object?>> kokoroJob(List<String> a) => kokoro(a[0], a[1]);
List<Map<String, Object?>> rasaJob(List<String> a) => rasa(a[0], a[1]);

/// RASA from another model file (a compressed version), Tamil and
/// Kannada, 6 threads.
List<Map<String, Object?>> variantJob(List<String> a) {
  threads = 6;
  final rows = rasa(a[0], a[1], model: a[2], ids: {0, 3});
  return rows;
}

/// Kokoro Hindi from another model file in kokoro-multi-lang-v1_0
/// (uncompressed, or its decoder compressed), 6 threads.
List<Map<String, Object?>> kokoroVariantJob(List<String> a) {
  threads = 6;
  return kokoro(a[0], a[1], dirName: 'kokoro-multi-lang-v1_0', model: a[2]);
}

/// One text per engine at a given thread count.
List<Map<String, Object?>> threadsJob(List<String> a) {
  threads = int.parse(a[2]);
  final rows = <Map<String, Object?>>[
    ...rasa(a[0], a[1], only: 1),
    ...kokoro(a[0], a[1], only: 1),
  ];
  return [for (final r in rows) {...r, 'id': '${r['id']}_t$threads'}];
}

List<Map<String, Object?>> kokoro(
  String models,
  String out, {
  int? only,
  String dirName = 'kokoro-int8-multi-lang-v1_0',
  String model = 'model.int8',
}) {
  sherpa.initBindings();
  final dir = '$models/kokoro/$dirName';
  final rows = <Map<String, Object?>>[];
  for (final (lang, jobs) in [
    ('hi', [('kokoro_hi_hf_alpha', texts['hi']!, 31), ('kokoro_hi_hm_omega', texts['hi']!, 33)]),
    ('en-us', [('kokoro_en_af_heart', texts['en']!, 3)]),
  ].take(only ?? 2)) {
    final sw = Stopwatch()..start();
    final tts = sherpa.OfflineTts(
      sherpa.OfflineTtsConfig(
        model: sherpa.OfflineTtsModelConfig(
          kokoro: sherpa.OfflineTtsKokoroModelConfig(
            model: '$dir/$model.onnx',
            voices: '$dir/voices.bin',
            tokens: '$dir/tokens.txt',
            dataDir: '$dir/espeak-ng-data',
            dictDir: '$dir/dict',
            lexicon: '$dir/lexicon-us-en.txt,$dir/lexicon-zh.txt',
            lang: lang,
          ),
          numThreads: threads,
        ),
      ),
    );
    final loadMs = sw.elapsedMilliseconds;
    rows.addAll(_sherpaRun(tts, loadMs, out, [
      for (final (id, text, sid) in jobs.take(only ?? jobs.length))
        (model == 'model.int8' ? id : '${id}_$model', text, sid, const <String, Object>{}),
    ]));
    tts.free();
  }
  return rows;
}

List<Map<String, Object?>> rasa(String models, String out, {int? only, String model = 'model', Set<int>? ids}) {
  sherpa.initBindings();
  final sw = Stopwatch()..start();
  final tts = sherpa.OfflineTts(
    sherpa.OfflineTtsConfig(
      model: sherpa.OfflineTtsModelConfig(
        vits: sherpa.OfflineTtsVitsModelConfig(
          model: '$models/rasa/$model.onnx',
          tokens: '$models/rasa/tokens.txt',
        ),
        numThreads: threads,
      ),
    ),
  );
  final loadMs = sw.elapsedMilliseconds;
  // The card warns that text ending in "." makes a short noise at the end.
  String strip(String t) => t.replaceAll(RegExp(r'[.।\s]+$'), '');
  final jobs = [
    ('rasa_ta_TAM_F_alexa', strip(texts['ta']!), 18, <String, Object>{'emotion_id': 0}),
    ('rasa_ta_TAM_F_book', strip(texts['ta']!), 18, <String, Object>{'emotion_id': 3}),
    ('rasa_kn_KAN_F_alexa', strip(texts['kn']!), 8, <String, Object>{'emotion_id': 0}),
    ('rasa_kn_KAN_M_book', strip(texts['kn']!), 9, <String, Object>{'emotion_id': 3}),
  ];
  final chosen = ids == null
      ? jobs.take(only ?? jobs.length).toList()
      : [for (final i in ids) jobs[i]];
  final rows = _sherpaRun(tts, loadMs, out, [
    for (final (id, text, sid, extra) in chosen)
      (model == 'model' ? id : '${id}_$model', text, sid, extra),
  ]);
  tts.free();
  return rows;
}


// ------------------------------------------------------------------ A1 ---

/// The Hindi passage in Kokoro's sound symbols, written by hand (ST-29 A1),
/// one string per sentence. "ã" is "a" and a combining tilde; Kokoro has
/// no "ɦ", so "h" stands in.
const hindiIpa = [
  'nəmˈəsteː.',
  'ˈaːʤ hˈəm ˈeːk nˈəiː kɪtˈaːb pəɽʰˈeːŋɡeː.',
  'jˈɛh kəhˈaːniː ˈeːk ʧʰˈoːʈeː seː ɡˈãːʋ kiː hɛː, ʤəhˈãː ˈeːk bˈuːɽʰaː kɪsˈaːn ˈəpneː bˈeːʈeː keː sˈaːtʰ rˈəhtaː tʰˈaː.',
  'hˈər sʊbˈəh ʋeː dˈoːnõː kʰˈeːt pər ʤˈaːteː tʰeː ˈɔːr ʃˈaːm koː ɡʰˈər lˈɔːʈteː tʰeː.',
];

List<Map<String, Object?>> a1RasaJob(List<String> a) {
  threads = 6;
  sherpa.initBindings();
  final dir = '${a[0]}/packs/rasa-1';
  final sw = Stopwatch()..start();
  final tts = sherpa.OfflineTts(
    sherpa.OfflineTtsConfig(
      model: sherpa.OfflineTtsModelConfig(
        vits: sherpa.OfflineTtsVitsModelConfig(
          model: '$dir/model.onnx',
          tokens: '$dir/tokens.txt',
        ),
        numThreads: threads,
      ),
    ),
  );
  final loadMs = sw.elapsedMilliseconds;
  String strip(String t) => t.replaceAll(RegExp(r'[.।\s]+$'), '');
  final rows = _sherpaRun(tts, loadMs, a[1], [
    ('a1_rasa_ta_F_book', strip(texts['ta']!), 18, <String, Object>{'emotion_id': 3}),
    ('a1_rasa_ta_F_alexa', strip(texts['ta']!), 18, <String, Object>{'emotion_id': 0}),
    ('a1_rasa_kn_M_book', strip(texts['kn']!), 9, <String, Object>{'emotion_id': 3}),
  ]);
  tts.free();
  return rows;
}

List<Map<String, Object?>> a1KokoroJob(List<String> a) {
  threads = 6;
  sherpa.initBindings();
  final dir = '${a[0]}/packs/kokoro-hi-1';
  final sw = Stopwatch()..start();
  final tts = sherpa.OfflineTts(
    sherpa.OfflineTtsConfig(
      model: sherpa.OfflineTtsModelConfig(
        kokoro: sherpa.OfflineTtsKokoroModelConfig(
          model: '$dir/model.onnx',
          voices: '$dir/voices.bin',
          tokens: '$dir/tokens.txt',
        ),
        numThreads: threads,
      ),
    ),
  );
  final loadMs = sw.elapsedMilliseconds;
  final points = [for (final s in hindiIpa) s.runes.toList()];
  final rows = <Map<String, Object?>>[];
  // The pack keeps 4 voices: 0 hf_alpha, 1 hf_beta, 2 hm_omega, 3 hm_psi.
  for (final (id, sid) in [('a1_kokoro_hi_hf_alpha', 0), ('a1_kokoro_hi_hm_omega', 2), ('a1_kokoro_hi_hf_beta', 1), ('a1_kokoro_hi_hm_psi', 3)]) {
    final cfg = sherpa.OfflineTtsGenerationConfig(sid: sid, phonemeCodepoints: points);
    var t = Stopwatch()..start();
    tts.generateWithConfig(text: '', config: cfg);
    final firstMs = t.elapsedMilliseconds;
    t = Stopwatch()..start();
    final audio = tts.generateWithConfig(text: '', config: cfg);
    final warmMs = t.elapsedMilliseconds;
    sherpa.writeWave(filename: '${a[1]}/$id.wav', samples: audio.samples, sampleRate: audio.sampleRate);
    rows.add(_row(id, loadMs, firstMs, warmMs, audio.samples.length, audio.sampleRate));
  }
  tts.free();
  return rows;
}

// ------------------------------------------------------------------ A2 ---

/// A new passage for A2, with numbers, an English word and nasal sounds.
const hindiA2 =
    'अध्याय 3. भारत एक विशाल देश है, जिसकी जनसंख्या लगभग 140 करोड़ है। '
    'यहाँ अनेक भाषाएँ बोली जाती हैं, और हर राज्य की अपनी संस्कृति है। '
    'क्या आपने कभी हिमालय के पहाड़ों को देखा है? सुबह की ठंडी हवा में '
    'चाय पीना बहुत अच्छा लगता है। इस PDF फ़ाइल में पूरी जानकारी दी गई है।';

List<Map<String, Object?>> a2KokoroJob(List<String> a) {
  threads = 6;
  sherpa.initBindings();
  final dir = '${a[0]}/packs/kokoro-hi-1';
  final symbols = {
    for (final l in File('$dir/tokens.txt').readAsLinesSync())
      if (l.trim().isNotEmpty) l.substring(0, l.lastIndexOf(' ')),
  };
  final lexicon = <String, String>{};
  for (final l in File('$dir/lexicon-en.txt').readAsLinesSync()) {
    final i = l.indexOf(' ');
    if (i > 0) lexicon[l.substring(0, i)] = l.substring(i + 1).replaceAll(' ', '');
  }
  final h = HindiPhonemes(english: (w) => lexicon[w], symbols: symbols);
  final sentences = h.sentences(hindiA2);
  File('${a[1]}/a2_sounds.txt').writeAsStringSync(sentences.join('\n'));
  final tts = sherpa.OfflineTts(
    sherpa.OfflineTtsConfig(
      model: sherpa.OfflineTtsModelConfig(
        kokoro: sherpa.OfflineTtsKokoroModelConfig(
          model: '$dir/model.onnx',
          voices: '$dir/voices.bin',
          tokens: '$dir/tokens.txt',
        ),
        numThreads: threads,
      ),
    ),
  );
  final points = [for (final s in sentences) s.runes.toList()];
  final rows = <Map<String, Object?>>[];
  for (final (id, sid) in [('a2_hi_hf_alpha', 0), ('a2_hi_hf_beta', 1), ('a2_hi_hm_omega', 2), ('a2_hi_hm_psi', 3)]) {
    final t = Stopwatch()..start();
    final audio = tts.generateWithConfig(
      text: '',
      config: sherpa.OfflineTtsGenerationConfig(sid: sid, phonemeCodepoints: points),
    );
    final ms = t.elapsedMilliseconds;
    sherpa.writeWave(filename: '${a[1]}/$id.wav', samples: audio.samples, sampleRate: audio.sampleRate);
    rows.add(_row(id, 0, ms, ms, audio.samples.length, audio.sampleRate));
  }
  tts.free();
  return rows;
}

// ------------------------------------------------------- all voices ---

/// Shravya's sample sentence (app/lib/src/voices/sample.dart) and the
/// trial passage where there is one.
const allRasa = [
  ('bn_Mitali', 2, 'নমস্কার। আপনার নথিগুলি এভাবে শোনা যাবে।'),
  ('bn_Arnab', 3, 'নমস্কার। আপনার নথিগুলি এভাবে শোনা যাবে।'),
  ('kn_Kavana', 8, 'ನಮಸ್ಕಾರ. ನಿಮ್ಮ ದಾಖಲೆಗಳು ಹೀಗೆ ಕೇಳಿಸುತ್ತವೆ.'),
  ('kn_Manju', 9, 'ನಮಸ್ಕಾರ. ನಿಮ್ಮ ದಾಖಲೆಗಳು ಹೀಗೆ ಕೇಳಿಸುತ್ತವೆ.'),
  ('ml_Lakshmi', 11, 'നമസ്കാരം. നിങ്ങളുടെ രേഖകൾ ഇങ്ങനെയാണ് കേൾക്കുക.'),
  ('mr_Sayali', 12, 'नमस्कार. तुमचे दस्तऐवज असे ऐकू येतील.'),
  ('mr_Omkar', 13, 'नमस्कार. तुमचे दस्तऐवज असे ऐकू येतील.'),
  ('pa_Simran', 15, 'ਸਤ ਸ੍ਰੀ ਅਕਾਲ। ਤੁਹਾਡੇ ਦਸਤਾਵੇਜ਼ ਇਸ ਤਰ੍ਹਾਂ ਸੁਣਾਈ ਦੇਣਗੇ।'),
  ('pa_Gurpreet', 16, 'ਸਤ ਸ੍ਰੀ ਅਕਾਲ। ਤੁਹਾਡੇ ਦਸਤਾਵੇਜ਼ ਇਸ ਤਰ੍ਹਾਂ ਸੁਣਾਈ ਦੇਣਗੇ।'),
  ('ta_Meena', 18, 'வணக்கம். உங்கள் ஆவணங்கள் இப்படித்தான் ஒலிக்கும்.'),
  ('te_Sravani', 19, 'నమస్కారం. మీ పత్రాలు ఇలా వినిపిస్తాయి.'),
];

List<Map<String, Object?>> allRasaJob(List<String> a) {
  threads = 6;
  sherpa.initBindings();
  final dir = '${a[0]}/packs/rasa-1';
  final tts = sherpa.OfflineTts(
    sherpa.OfflineTtsConfig(
      model: sherpa.OfflineTtsModelConfig(
        vits: sherpa.OfflineTtsVitsModelConfig(
          model: '$dir/model.onnx',
          tokens: '$dir/tokens.txt',
        ),
        numThreads: threads,
      ),
    ),
  );
  String strip(String t) => t.replaceAll(RegExp(r'[.।\s]+$'), '');
  final rows = _sherpaRun(tts, 0, a[1], [
    for (final (id, sid, text) in allRasa)
      ('voice_$id', strip(text), sid, <String, Object>{'emotion_id': 3}),
  ]);
  tts.free();
  return rows;
}

/// The 4 Hindi voices from Kokoro's uncompressed model (54 voices; the
/// Hindi ones are 31 to 34), with Shravya's own sounds.
List<Map<String, Object?>> allHindiJob(List<String> a) =>
    hindiModelJob([a[0], a[1], 'model']);

/// The 4 Hindi voices with model file a[2] of kokoro-multi-lang-v1_0.
List<Map<String, Object?>> hindiModelJob(List<String> a) {
  threads = 6;
  sherpa.initBindings();
  final dir = '${a[0]}/kokoro/kokoro-multi-lang-v1_0';
  final pack = '${a[0]}/packs/kokoro-hi-1';
  final symbols = {
    for (final l in File('$pack/tokens.txt').readAsLinesSync())
      if (l.trim().isNotEmpty) l.substring(0, l.lastIndexOf(' ')),
  };
  final h = HindiPhonemes(symbols: symbols);
  final points = [
    for (final s in h.sentences('नमस्ते। आपके दस्तावेज़ ऐसे सुनाई देंगे।'))
      s.runes.toList(),
  ];
  final tts = sherpa.OfflineTts(
    sherpa.OfflineTtsConfig(
      model: sherpa.OfflineTtsModelConfig(
        kokoro: sherpa.OfflineTtsKokoroModelConfig(
          model: '$dir/${a[2]}.onnx',
          voices: '$dir/voices.bin',
          tokens: '$dir/tokens.txt',
        ),
        numThreads: threads,
      ),
    ),
  );
  final rows = <Map<String, Object?>>[];
  for (final (id0, sid) in [('hi_Ananya', 31), ('hi_Kavya', 32), ('hi_Arjun', 33), ('hi_Rohan', 34)]) {
    final id = a[2] == 'model' ? id0 : '${id0}_${a[2]}';
    final cfg = sherpa.OfflineTtsGenerationConfig(sid: sid, phonemeCodepoints: points);
    tts.generateWithConfig(text: '', config: cfg);
    final t = Stopwatch()..start();
    final audio = tts.generateWithConfig(text: '', config: cfg);
    final ms = t.elapsedMilliseconds;
    sherpa.writeWave(filename: '${a[1]}/voice_$id.wav', samples: audio.samples, sampleRate: audio.sampleRate);
    rows.add(_row(id, 0, ms, ms, audio.samples.length, audio.sampleRate));
  }
  tts.free();
  return rows;
}
