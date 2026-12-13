// The voice packs and natural voices, fixed in the app (ST-29 plan 3.2,
// 3.3). Nothing about them is read from the internet: only the pack files
// themselves, checked against the sizes and checksums here.

/// How a pack's model reads text.
enum PackKind {
  /// AI4Bharat RASA (VITS): Indian scripts, letter by letter.
  rasa,

  /// Kokoro: sound symbols, from Shravya's Hindi rules.
  kokoro,
}

class PackFile {
  const PackFile(this.name, this.size, this.sha256);

  /// The file's name in the pack's folder.
  final String name;
  final int size;

  /// Lower-case hex.
  final String sha256;
}

class Pack {
  const Pack({
    required this.id,
    required this.kind,
    required this.files,
    required this.credit,
  });

  /// Also the folder's name and the start of the release files' names.
  final String id;
  final PackKind kind;
  final List<PackFile> files;

  /// Whose voices they are ("AI4Bharat, IIT Madras").
  final String credit;

  int get size => files.fold(0, (s, f) => s + f.size);

  /// Where [file] is downloaded from: the `voices-1` release of the
  /// project's repository (spec Q3).
  Uri url(PackFile file) => Uri.parse(
    'https://github.com/NitheshaShetty/Shravya/releases/download/'
    '$release/$id.${file.name}',
  );

  static const release = 'voices-1';
}

const rasaPack = Pack(
  id: 'rasa-1',
  kind: PackKind.rasa,
  credit: 'AI4Bharat, IIT Madras',
  files: [
    PackFile(
      'model.onnx',
      79935387,
      'ec75f9839827ef30f773d8008369452b694f0782ec7400977d67a9b1bc00a5cd',
    ),
    PackFile(
      'tokens.txt',
      9556,
      '32ad56b2533484ccd61f8c783cc32b1f90ae06e65469476548c2f832eb6d3a9c',
    ),
  ],
);

const kokoroHindiPack = Pack(
  id: 'kokoro-hi-1',
  kind: PackKind.kokoro,
  credit: 'Kokoro',
  files: [
    PackFile(
      'lexicon-en.txt',
      5956885,
      '7daaab53a181be9885b853a8582bf1838186317e5dadacbcef9c426d6fa0da14',
    ),
    PackFile(
      'model.onnx',
      180691285,
      'bb4866900888647f55638bfdcd93499be67f76d82d4cc0a4ebdb6c8302ed6102',
    ),
    PackFile(
      'tokens.txt',
      687,
      '6ebb6bb288f20f3ae8d004d3c2ca27697da27c037d75e81a60e2a6a663f95425',
    ),
    PackFile(
      'voices.bin',
      2088960,
      '6bee3f484cdef1f4846c6c0d8ac8e7b3723978fcf69c0a9fc25ec3870f1bc121',
    ),
  ],
);

const packs = [rasaPack, kokoroHindiPack];

Pack? packById(String id) {
  for (final p in packs) {
    if (p.id == id) return p;
  }
  return null;
}

/// RASA's style for reading (spec Q4): "book".
const rasaBookStyle = 3;

class NaturalVoice {
  const NaturalVoice({
    required this.pack,
    required this.speaker,
    required this.locale,
    required this.name,
    required this.female,
  });

  final Pack pack;

  /// The speaker's number in the pack's model.
  final int speaker;
  final String locale;

  /// A friendly name ("Ananya"); the model's own speaker codes never show.
  final String name;
  final bool female;

  /// The voice id kept in settings: `natural:<pack>:<speaker>`.
  String get id => 'natural:${pack.id}:$speaker';

  @override
  String toString() => 'NaturalVoice($id, $locale)';
}

/// Every natural voice (spec 4.1), in the order they are listed.
const naturalVoices = [
  // Hindi: Kokoro (the pack keeps hf_alpha, hf_beta, hm_omega, hm_psi).
  NaturalVoice(
    pack: kokoroHindiPack,
    speaker: 0,
    locale: 'hi-IN',
    name: 'Ananya',
    female: true,
  ),
  NaturalVoice(
    pack: kokoroHindiPack,
    speaker: 1,
    locale: 'hi-IN',
    name: 'Kavya',
    female: true,
  ),
  NaturalVoice(
    pack: kokoroHindiPack,
    speaker: 2,
    locale: 'hi-IN',
    name: 'Arjun',
    female: false,
  ),
  NaturalVoice(
    pack: kokoroHindiPack,
    speaker: 3,
    locale: 'hi-IN',
    name: 'Rohan',
    female: false,
  ),
  // RASA: the model's speaker numbers.
  NaturalVoice(
    pack: rasaPack,
    speaker: 2,
    locale: 'bn-IN',
    name: 'Mitali',
    female: true,
  ),
  NaturalVoice(
    pack: rasaPack,
    speaker: 3,
    locale: 'bn-IN',
    name: 'Arnab',
    female: false,
  ),
  NaturalVoice(
    pack: rasaPack,
    speaker: 8,
    locale: 'kn-IN',
    name: 'Kavana',
    female: true,
  ),
  NaturalVoice(
    pack: rasaPack,
    speaker: 9,
    locale: 'kn-IN',
    name: 'Manju',
    female: false,
  ),
  NaturalVoice(
    pack: rasaPack,
    speaker: 11,
    locale: 'ml-IN',
    name: 'Lakshmi',
    female: true,
  ),
  NaturalVoice(
    pack: rasaPack,
    speaker: 12,
    locale: 'mr-IN',
    name: 'Sayali',
    female: true,
  ),
  NaturalVoice(
    pack: rasaPack,
    speaker: 13,
    locale: 'mr-IN',
    name: 'Omkar',
    female: false,
  ),
  NaturalVoice(
    pack: rasaPack,
    speaker: 15,
    locale: 'pa-IN',
    name: 'Simran',
    female: true,
  ),
  NaturalVoice(
    pack: rasaPack,
    speaker: 16,
    locale: 'pa-IN',
    name: 'Gurpreet',
    female: false,
  ),
  NaturalVoice(
    pack: rasaPack,
    speaker: 18,
    locale: 'ta-IN',
    name: 'Meena',
    female: true,
  ),
  NaturalVoice(
    pack: rasaPack,
    speaker: 19,
    locale: 'te-IN',
    name: 'Sravani',
    female: true,
  ),
];

NaturalVoice? naturalVoiceById(String id) {
  for (final v in naturalVoices) {
    if (v.id == id) return v;
  }
  return null;
}
