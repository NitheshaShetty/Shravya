# ST-29 · Natural Indian voices on the phone: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) |
| **Plan** | [plan.md](plan.md) |
| **Status** | Approved, 2026-12-13; in progress |

Pushes, the GitHub release and package installs are asked first. **(you)**
marks steps that need you.

## A. The engine

- [x] **A1. sherpa-onnx 2.0.4 proven in the trial app** (plan 3.1): RASA
  with `emotion_id`; Kokoro from tokens (no espeak), using sound symbols
  written by hand for one Hindi sentence; a Kokoro voices file trimmed to
  the 4 Hindi voices, its metadata changed to match.
  - **Check:** on the Nord: all three run, speed within 10% of the trial's
    (RASA 2.1, Kokoro 1.55), the recordings sound right (you listen).
  - *2026-12-13:* done on the Nord. RASA pack with styles: 2.0 to 2.15×.
    Kokoro Hindi from hand-written sounds (`phonemeCodepoints`), no
    lexicon or espeak needed: 1.44 to 1.55× for the 4 voices, 800 MB.
    The trimmed voices file (2 MB for 4 voices) loads. Kokoro has no "ɦ"
    sound symbol: "h" stands in. Packs made by `make_packs.py`: RASA
    79.9 MB, Hindi 188.7 MB. Recordings sent to the user.
- [x] **A2. Hindi pronunciation** (plan 3.5): `hindi_phonemes.dart` and
  its rules; the 200-word reference from espeak-ng (installing
  `piper-phonemize` on the PC asked first), kept as a test fixture.
  - **Check:** unit tests for each rule; at least 95% of the 200 words
    match; a Hindi passage through Kokoro sounds right (you listen).
  - *2026-12-13:* rules written (`lib/src/natural/hindi_phonemes.dart`),
    30 rule tests pass. A new passage (numbers, "PDF", nasal sounds, a
    question) made with them on the Nord, all 4 voices, 1.38 to 1.55×;
    recordings sent to the user. **Open:** the 200-word reference needs
    `piper-phonemize` on the PC; installing it was blocked and is asked.
    Long vowels before anusvara are nasal (सैंतालीस), short ones take the
    next stop's nasal (संत).
  - *2026-12-13 (later):* `piper-phonemize` has no Windows version; the
    user chose `espeakng-loader` instead (same espeak-ng, PC only).
    Reference: `test/natural/fixtures/hindi_espeak_200.tsv`, made by
    `tools/voice_bench/tool/espeak_hi.py`. First compare: 30% the same.
    espeak writes Hindi with other symbols (ɾ, c, ɟ, ʂ, "ʌ" for a
    stressed "a", "r." for ड़), and Kokoro learned those, so the rules now
    follow them; also espeak's stress (the last heavy syllable), the "a"
    kept after ह and next to anusvara, short final ई, short nasal vowels,
    doubled stops. Now **191 of 200 (95.5%)**; the rest are espeak quirks
    (गाँव "ãnʋ"). 60 tests pass. The user approved the Hindi voices made
    with the clean pack; the passage made with the new rules was sent.
  - *2026-12-13:* Hindi pack rebuilt with the clean compression
    (`tool/kokoro_quant_tail.py`: decoder static int8 but its last 3
    layers): 188.8 MB, 1.5 to 1.57× on the Nord for the passage, hiss
    0.12 to 0.16 (clean is 0.10 to 0.13). Catalog checksum updated.
- [x] **A3. Worker and natural engine** (plan 3.4): `synth_worker.dart`,
  `natural_engine.dart`; sherpa-onnx 2.0.4 added to the app.
  - **Check:** unit tests with a fake worker and player: events in order,
    word positions from time, volume per text, stop, re-prepare on speed
    change, the speed factor, freeing after 60 s.
  - *2026-12-13:* written: `catalog.dart`, `pieces.dart` (speech made one
    sentence at a time; the first piece at most 60 letters, so the first
    words come soon), `synth_worker.dart` (an isolate, WAV files),
    `clip_player.dart` (just_audio list, gapless), `natural_engine.dart`,
    `routing_engine.dart`; `speedOfRate` in `speed.dart`. 52 tests pass;
    full suite 1,062. Not yet run on the phone (A4).
    - Learned: sherpa's `speed` makes shorter audio, so the phone keeps up
      at any reading speed when it makes speech faster than it plays (a
      factor above 1), not above the reading speed as spec 4.3 says.
    - **Hiss:** the user heard noise in every compressed Kokoro Hindi
      recording. Measured (spectral flatness): uncompressed 0.10 to 0.13,
      compressed 0.27 to 0.31; RASA compressed is as clean as its original.
      The cause: the last 3 decoder layers (`conv_post` and the two
      inverse-STFT `ConvTranspose`). Keeping them fp32 ("A"): 0.12 to
      0.17, and 1.09 to 1.33× on the Nord for the short sample sentence.
      Keeping the decoder's second half fp32 ("C") is clean but 0.7×. The
      user checked all 15 voices (uncompressed Hindi): all OK. Version A
      sent for the user to judge.
- [x] **A4. Routing, reading and background** (plan 1, 3.4):
  `routing_engine.dart`; `RawVoice.natural`; the media bridge skips the
  silent sound for natural voices.
  - **Check:** all reading, player, Go to, resume, sleep and background
    tests pass with the phone engine and again with a fake natural one.
  - *2026-12-13 (stopped for the day):* written: `pack_store.dart`,
    `pack_state.dart`, `natural_setup.dart` (the router at start-up in
    `main.dart`); only installed packs' voices are listed; the media
    bridge skips the silent sound with a natural voice.
    `natural_reading_test.dart` reads a whole document through the router
    with a natural voice (6 tests); all 66 natural tests pass. **Next:**
    re-run the full suite (stopped before it ended), tick A4, then B2.
  - *2026-12-14:* full suite 1,090 pass (54 goldens skipped, Linux only).
    The player, Go to, resume and sleep suites run with the phone engine
    only; with a natural voice, the router passes the same events, and
    `natural_reading_test.dart` covers reading to the end, the place,
    pause and play, speed and the silent sound. The rest is checked on
    the Nord in D2.

## B. The packs

- [ ] **B1. Pack files and catalog** (plan 3.2): `make_packs.py`; the two
  packs made; `catalog.dart` with their sizes and SHA-256.
  - **Check:** the made files load in the trial app on the Nord; catalog
    tests (ids unique, every voice's pack exists).
  - *2026-12-14:* packs made on 2026-12-13 (`E:\NS\MOBILE_APP\voice-packs`,
    not in the repo; the Hindi model is the clean "tail" version). Catalog
    tests are in `downloader_test.dart`. The Nord load check is part of D2.
- [x] **B2. Downloader and pack store** (plan 3.2): resume, progress,
  cancel, checksum, free space (`app.shravya/storage`), remove.
  - **Check:** tests with a local fake server: resume after a break, a
    bad checksum, cancel, no space, remove frees the space.
  - *2026-12-14:* `downloader.dart` (`.part` files, Range resume, redirects
    followed by hand so the Range goes along, SHA-256 in a background
    isolate, `crypto` now a direct dependency), `pack_store.dart`, the
    `freeBytes` channel in `MainActivity.kt` and `AppDelegate.swift`.
    Tests with a local server: `downloader_test.dart`.
- [x] **B3. Backups, internet, policy** (plan 3.2, 3.6): `voices/` left
  out of backups (Android rules, iPhone mark); `INTERNET` in the manifest
  and the allowed list; the network-use guard test; the policy (both
  copies) and `store-privacy.md`.
  - **Check:** backup rule and mark tests; the permission check passes
    with the new list and still fails on any other new permission; the
    guard test fails if another file opens a connection.
  - *2026-12-14:* rules and test updated; packs marked on iPhone in
    `natural_setup.dart`; INTERNET in the manifest and the allowed list;
    `network_guard_test.dart`; policy (both copies) and store answers
    updated. The Settings privacy line now says "never sends your
    documents" (was "sends nothing").
  - *2026-12-14:* CI run 49229161005: the release APK passed the
    permission check with the new list (the step's name no longer says
    "no internet"). Its golden images are committed: the 6 natural ones
    (offer, downloading, Settings) and Settings with the new privacy line.

## C. Screens

- [x] **C1. Voices list and names** (spec 4.1, plan 3.3): natural voices
  first and marked, names from the catalog, "Voice by …"; the document's
  voice; a missing pack is a missing voice.
  - **Check:** widget tests for each language, installed and not.
  - *2026-12-14:* natural voices whose pack isn't on the phone are listed
    from the catalog (`VoiceList.toGet`, `VoiceInfo.installed`), with
    "Voice pack needed" and a download button instead of a sample; tapping
    one gets the pack, never chooses it. Natural first in each language,
    tags "Natural · Female", "Voice by …" under the name. Offered only when
    `naturalOfferProvider` is set (in `main.dart`), so the ST-12 tests and
    goldens see the phone's voices only.
    - Decided: the automatic choice (ST-12) takes a phone voice first; a
      natural voice only when no phone voice speaks the document's
      language (a Tamil document on a phone with no Tamil voice), never as
      a fallback for another language.
- [x] **C2. Pack card and Settings** (spec 4.2): "Get the voice pack (80
  MB)", progress and Cancel, errors; Settings "Voice packs" with size and
  Remove.
  - **Check:** widget tests for each state; TalkBack labels.
  - *2026-12-14:* `pack_card.dart` (in the voice list above voices to get,
    and on the document's voice card when its language has one),
    `pack_state.dart` (downloads, progress by 1%, cancel, remove),
    `voice_packs_section.dart` in Settings. `natural_screens_test.dart`:
    15 tests (list, card states, errors, Settings, the automatic choice).
    Full suite 1,105 pass. TalkBack on the phone is in D2.
- [x] **C3. Samples, the speed note, errors** (spec 4.3, 4.4, 7): natural
  samples; "This voice can't keep up at 2× on this phone" with the speed
  that works; "The natural voice stopped" with the phone voice.
  - **Check:** widget tests; reading tests for each case.
  - *2026-12-14:* samples already went through the natural engine (A3);
    every natural language has a sample sentence (ST-12).
    - Speed note: the engine reports a voice's pace once measured on 3
      pieces (measured again after a speed change). Below 0.95, reading
      says once per voice and speed "This voice can't keep up at 2× on
      this phone. 1.25× works." (speed × pace × 0.9, down to a step). It
      is a note under the buttons; the speed control is right there. No
      button for the phone voice: "Change" on the voice card does that.
    - The natural voice fails: it is set aside for the session
      (`stoppedNaturalProvider`; choosing it again clears that), reading
      goes on from the sentence with the phone's best voice for the
      document, and says "The natural voice stopped. Reading with the
      phone's voice."
    - Download errors now use spec 7's words.
    - The media bridge asks reading whether a natural voice reads
      (`readsNatural`), so the fallback gets the silent sound again.
    - Tests in `natural_reading_test.dart` (9).
- [x] **C4. Accessibility and goldens:** the ST-08 set on every new state,
  light and dark, 200% text.
  - **Check:** the full suite passes on the PC (goldens wait for Linux).
  - *2026-12-14:* `natural_accessibility_test.dart`: the pack card
    (offer, downloading, failed), downloaded rows and Settings, light and
    dark, 100% and 200% text: tap targets, labels, contrast (12 tests).
    Found and fixed: Remove and Cancel merged into the text around them
    for screen readers (now `container: true`). Goldens
    `natural_{offer,downloading,settings}_{light,dark}` added; they are
    made by the `app.yml` "update-goldens" run after the push (D1). Full
    suite 1,120 pass (60 goldens skipped).

## D. Release and phones

- [ ] **D1. (you) Push and the pack release, asked first:** the
  `voices-1` GitHub release with the pack files and credits; goldens made
  on Linux, checked, committed.
  - **Check:** the `app` run is green (the permission step included); the
    files download from the release with the right checksums.
- [ ] **D2. (you) On the Nord:** get both packs in the app, read Hindi and
  Tamil documents; `nord_natural_test.sh` (speed factor, first words,
  memory); 30 minutes screen off (no gaps over 1 s, battery used);
  TalkBack.
  - **Check:** spec 6 thresholds met; results recorded.
  - *2026-12-14, Hindi (Ananya) in progress:* the Hindi pack downloads.
    Fixed on the phone:
    - **Reading stalled after 6 s.** The clip player changed just_audio's
      list from inside its own event, and the lists drifted apart. Every
      list change now waits for the one before (`clip_player.dart`).
    - **First words took 3.5 s.** Most of it was loading the model. The
      model now loads when a document with a natural voice opens
      (`warmNaturalProvider`); it is freed after 5 minutes if nothing is
      read. First words now come in 1.9 s.
    - **Pieces:** the first piece is 24 letters, and each limit after it
      is 1.3 times the one before, up to 160. Making pieces grow only
      after long pieces was tried and dropped: pieces stayed short, and
      short pieces are made more slowly (1.1 times faster than they play,
      against 1.4).
    - **5 pieces ahead** instead of 3, and **4 cores** instead of 6 (the
      same speed).
    - Measured with a log line per piece (letters, length, time to make).
    - Results: the Nord makes Hindi **1.4 times** faster than it plays
      (spec: 1.5). Once going, it played 2 minutes 15 seconds without a
      break. There are still 4 short gaps in the first 18 s (0.5 to 1.1 s).
    - **Pieces made before Play:** while nothing is read (document open,
      paused, stopped), the first 3 pieces of what Play will read are made
      (up to 8 s; `NaturalEngine.premake`, `ReadingController.firstText`).
      Play uses them; other text, speed or voice drops them. On the Nord:
      sound 0.3 s after Play, then **7 minutes without a single gap**
      (17:09:50 to 17:16:49).
    - **After a pause** nothing was made ahead at first: the provider was
      watched by the tabs, and Riverpod pauses a hidden screen's providers
      (the player hides the tabs). It is now watched by the app itself
      (`app.dart`). It also waits while a newly opened document's voice
      loads (it briefly made Hindi pieces for a Tamil document).
  - *2026-12-14, Tamil (Meena):* the 80 MB pack downloads and loads. Sound
    0.2 s after Play; the Nord makes Tamil **1.6 times** faster than it
    plays (spec: 2.0; enough at 1×). Two pauses: each time the first
    pieces were made while paused, and Play started at once; no gaps.
  - *2026-12-14, Hindi with a document of many short lines:* gaps up to
    10 s. The Nord made Kokoro Hindi only 0.83 to 0.92 times as fast as
    it plays: each short line is its own piece (22 of 94 pieces had 10
    letters or fewer, about 0.5 s of fixed cost each), and the phone was
    warm (battery 39.8 °C). **Decision (the user):** the Nord is 6 years
    old; it is tested for function, and its speed is not a blocker. The
    speed thresholds are checked on the Pixel (D3). The text read from a
    PDF must be right.
  - *2026-12-14, screen off, Tamil long text:* the app was stopped after
    4 minutes ("excessive cpu"). A notification sound paused reading; the
    service let go of the foreground on pause; 2 s later reading went on
    from the background, and Android 12 refused to start the service
    again. Fix (in ST-15's code): while reading waits to go on after a
    short interruption, the controls show it as waiting (buffering, with
    Pause), so the service stays. Without an interruption, 4 minutes with
    the screen locked kept the service and media priority (checked every
    10 s).
  - *2026-12-14, numbers:* the RASA voices skip digits ("Skip unknown
    character" for 1 and 7): "பகுதி 17" is read without the number. Hindi
    already reads numbers as words. Fixed: digits are said as words
    before RASA speaks (`spell_numbers.dart`), with CLDR's number rules
    for the pack's 7 languages (`number_rules.dart`, made by
    `tool/cldr_number_rules.py` from unicode-org/cldr `common/rbnf`;
    Unicode License v3 on the licence page). Tests: known numbers per
    language, and 0 to 100,000 leave no digits.
  - *2026-12-15, the service fix on the Nord:* a 1-minute timer rang while
    reading Tamil with the screen locked, 3 times. Each time reading
    paused, the service stayed on (shown as waiting), and reading went on
    0.1 to 0.2 s after the timer, with no refusal from Android. Reading
    was paused by hand about 10 s later each time, so a long run after an
    interruption is **not checked yet** (on 2026-12-14 the app was stopped
    about 2 minutes after one). Still to do with the 30-minute run. The
    numbers still need checking by ear.
- [ ] **D3. (you) On the Pixel 10a:** pair it with the PC; the same
  checks; memory with Kokoro (spec Q5).
- [ ] **D4. iOS build,** asked first.
  - **Check:** the build passes.

## E. Close

- [ ] **E1. `verification.md`, README, `CLAUDE.md`, story table.**
