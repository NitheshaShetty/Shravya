# ST-29 · Natural Indian voices on the phone: Plan

| | |
|---|---|
| **Spec** | [spec.md](spec.md) (approved 2026-12-13; Q1: (a), the app downloads voice packs and uses the internet only for that) |
| **Status** | Approved, 2026-12-13 |

## 1. Approach

The reading code (ST-13) speaks through one interface, `VoiceEngine`:
`prepare(voice, rate)`, `enqueue(text, volume)`, and a stream of
`SpeechStarted` / `SpeechWord` / `SpeechDone` events. A second engine,
`NaturalEngine`, implements the same interface. A small `RoutingEngine`
sends each call to the phone engine or the natural one, by the voice.
The reading controller, player, Go to, the saved place and the sleep
timer don't change.

The natural engine makes speech in a **worker isolate** (sherpa-onnx),
one chunk ahead, and plays it with **just_audio** (already used for the
silent sound, ST-15) from Shravya's own process.

Voice packs are plain files attached to a GitHub release of this repo,
downloaded with Dart's own `HttpClient`; their list, sizes and checksums
are fixed in the app, so nothing is read from the internet except the
files themselves.

## 2. New and changed files

| File | What |
|---|---|
| `lib/src/natural/catalog.dart` | The packs and voices, fixed in the app: pack id, files (name, size, SHA-256), URL; voices (id, family, speaker id, locale, friendly name, gender) |
| `lib/src/natural/pack_store.dart` | Packs on the phone: `voices/<pack>/` in the support folder; installed, size, remove |
| `lib/src/natural/downloader.dart` | Download with resume (HTTP Range), progress, cancel, SHA-256 check, free-space check |
| `lib/src/natural/hindi_phonemes.dart` | Hindi text to Kokoro's sound symbols (4.5) |
| `lib/src/natural/synth_worker.dart` | The isolate: loads one model, makes speech for a text, returns PCM; frees the model when told |
| `lib/src/natural/natural_engine.dart` | `VoiceEngine` for natural voices: queue, player, events, volume, speed factor |
| `lib/src/natural/routing_engine.dart` | Phone or natural, by the voice |
| `lib/src/natural/packs_view.dart` | "Get the voice pack" card, progress, Settings rows |
| `lib/src/voices/voice_engine.dart` | `RawVoice` gains `natural` (null for phone voices) |
| `lib/src/voices/voice_info.dart`, `voice_list.dart` | Natural voices first, marked; names from the catalog |
| `lib/src/voices/sample.dart` | Samples through the routing engine |
| `lib/src/background/media_bridge.dart` | No silent sound while a natural voice plays (it plays real sound) |
| `lib/src/settings/settings_screen.dart` | "Voice packs" section |
| `android/.../AndroidManifest.xml`, `res/xml/*rules.xml` | `INTERNET`; `voices/` left out of backups |
| `ios/Runner/AppDelegate.swift` (no change), `privacy/backup_exclusion.dart` | Also marks `voices/` |
| `tool/allowed_permissions.txt` | `android.permission.INTERNET`, with the reason |
| `docs/privacy-policy.md`, `assets/privacy_policy.md`, `docs/store-privacy.md` | The new promise (4.7) |
| `tools/voice_bench/tool/make_packs.py` | Makes the pack files from the trial's models (compress, metadata, trim) and prints the catalog entries |

## 3. Details

### 3.1 The engine library

- **sherpa_onnx 2.0.4** (Apache 2.0, no GPL; 1.13.8 had espeak-ng, GPL).
- RASA: VITS config, `extra: {'emotion_id': n}`.
- Kokoro: no lexicon or espeak; each request passes **tokens** (sound
  symbols turned into Kokoro's ids) through
  `OfflineTtsGenerationConfig.tokens` / `phonemeCodepoints` (2.0's way).
- **First task (A1)** proves both on the Nord with 2.0.4 in the trial app
  before the app is touched: RASA with emotion; Kokoro from tokens; a
  Kokoro voices file trimmed to the 4 Hindi voices (metadata `n_speakers`
  and names changed to match), saving 26 MB.
- App size: the engine's libraries add about 30 MB per phone type.

### 3.2 The packs

| Pack | Files | Size |
|---|---|---|
| `rasa-1` | `model.onnx` (decoder static int8, metadata kept), `tokens.txt` | about 80 MB |
| `kokoro-hi-1` | `model.onnx` (decoder static int8), `voices.bin` (4 Hindi voices), `tokens.txt`, `lexicon-en.txt` (English words in Hindi text) | about 190 MB |

- Made by `make_packs.py` (repeatable), attached to a GitHub release
  `voices-1` (**asked first**). URL:
  `https://github.com/NitheshaShetty/Shravya/releases/download/voices-1/<file>`.
- The release notes give the credits and licences (CC BY 4.0 for RASA,
  Apache 2.0 for Kokoro).
- Downloads go to `voices/<pack>/<file>.part`, renamed when the checksum
  matches; a pack counts as installed only when every file is there and
  checked. Resume uses `Range` from the `.part` size.
- Free space: a small channel `app.shravya/storage` (`freeBytes`:
  Android's `StatFs`, iOS's `volumeAvailableCapacity`). A download needs
  the pack's size plus 50 MB.
- `voices/` is left out of backups: Android rules gain
  `<exclude domain="file" path="voices/"/>` in all three places; iOS marks
  the folder at start, as `imports/`.

### 3.3 Voices

- Natural voices are listed only for languages Shravya offers, from the
  catalog, whether or not the pack is on the phone (not installed: "Get
  the voice pack").
- Names (Q in tasks, easy to change): Hindi: Ananya, Kavya (female),
  Arjun, Rohan (male). Bengali: Mitali, Arnab. Kannada: Kavana, Manju.
  Malayalam: Lakshmi. Marathi: Sayali, Omkar. Punjabi: Simran, Gurpreet.
  Tamil: Meena. Telugu: Sravani.
- RASA style: **book** (3), from spec Q4.
- Saved voice ids: `natural:<pack>:<speaker>` (ST-12's saved voice keeps
  working; a missing pack is a "missing voice").

### 3.4 Making and playing speech

- **Worker:** one long-lived isolate per reading session; messages:
  `load(pack, files)`, `make(text, speaker, speed, extra)` returns
  `Float32List` PCM (transferred, not copied), `free()`. Loaded on
  `prepare`, freed 60 s after reading stops.
- **Ahead:** the controller already keeps `queuedChunks` chunks queued;
  the engine makes them in order, and starts playing the first as soon as
  it is ready (first words within 2 s: the first chunk is short, as
  today).
- **Player:** just_audio with a playlist of in-memory WAV sources (one per
  chunk); `SpeechStarted` when a chunk starts, `SpeechDone` when it ends.
- **Words:** `SpeechWord` events from the time played: the chunk's
  characters spread over its length, sent at each sentence start and
  every 500 ms, so the text view and the saved place follow.
- **Speed:** made at the chosen speed (sherpa's `speed`); a speed change
  re-prepares, as it does today.
- **Volume** (the fade): the player's volume, set when each queued text
  starts.
- **Speed factor:** measured on the first chunks (seconds made per second
  of work), kept per voice; if below the chosen speed, `ReadingState`
  says so once (4.3) and offers the highest step that works.
- **Background:** the media bridge skips the silent sound while the
  natural engine plays; audio focus, lock screen, headset and
  interruptions work through the existing bridge.

### 3.5 Hindi pronunciation

- Rules in Dart: consonants and vowel signs to IPA as Kokoro expects;
  **schwa deletion** (word-final and the standard medial rule); nasal
  vowels (chandrabindu, anusvara before a consonant becomes the matching
  nasal); nukta letters; conjuncts with virama; visarga; stress marks as
  Kokoro uses them; numbers to Hindi words; Latin-script words from the
  English word list, else spelled.
- **Reference:** espeak-ng's Hindi output for a 200-word test set, made
  once on the PC (the `piper-phonemize` Python package; asked before
  installing; GPL, used only as a development reference, never shipped),
  kept as a test fixture. Goal: 95% of words match (spec 6), then by ear.

### 3.6 Privacy and permission

- `INTERNET` added; `allowed_permissions.txt` lists it with "only to
  download voice packs" and the CI guard stays.
- Only `downloader.dart` opens network connections; a test fails if any
  other file uses `HttpClient`, `Socket` or `http`.
- Policy: "Your documents never leave your phone. Shravya goes online only
  to download a voice pack you ask for, from GitHub. Nothing about you or
  your documents is sent; GitHub sees the download as any website does."
  Store answers updated to match (still no data collected).

## 4. Tests

- Unit: catalog (sizes, ids unique), downloader (resume, bad checksum,
  cancel, no space; with a local fake server), pack store, Hindi
  phonemes (rules and the 200-word reference), routing, natural engine
  with a fake worker and a fake player (events, words, volume, speed
  factor), the network-use guard.
- Widget: natural voices in the list, the pack card and its progress,
  Settings rows, the "too slow" note, errors; goldens for the new states;
  accessibility (ST-08 set).
- Phone: `tool/nord_natural_test.sh` (profile, `flutter drive`): speed
  factor, first words, memory; 30 minutes screen off by hand (gaps,
  battery); TalkBack.

## 5. Risks

| Risk | What we do |
|---|---|
| sherpa 2.0.4's token input or emotion doesn't work as the trial's 1.13.8 | A1 checks first, before any app change |
| Hindi rules sound wrong | Reference test set and listening; English word list for mixed text |
| Long listening heats the phone and slows it | 30-minute test; the speed note; buffer of two chunks |
| Memory (Kokoro about 850 MB) | Measured on the Pixel (spec Q5); free the model when idle |
| GitHub release files are deleted or renamed | The catalog fixes names and checksums; the release is never edited, a new one is made for new packs |
| App size | Per-phone-type builds for testers; Play splits by type |

## 6. Order

A. Engine: A1 sherpa 2.0.4 proven in the trial (tokens, emotion, trimmed
voices); A2 Hindi phonemes and reference; A3 worker and natural engine;
A4 routing, reading and background.

B. Packs: B1 pack files and catalog; B2 downloader and store; B3 backups,
permission, policy, store answers.

C. Screens: C1 voices list and names; C2 pack card and Settings; C3
samples, the speed note, errors; C4 accessibility and goldens.

D. Release of the pack files (asked), CI, Nord and Pixel, iOS build.

E. Verification and notes.
