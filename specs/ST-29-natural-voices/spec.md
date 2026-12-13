# ST-29 · Natural Indian voices on the phone: Spec

| | |
|---|---|
| **Status** | Approved, 2026-12-13. Q1: **(a)**, the app downloads voice packs and uses the internet only for that |
| **Depends on** | ST-12, ST-13, ST-15, ST-19, ST-25; the voice trial (`tools/voice_bench`) |
| **Phase** | 1 (before ST-27, by the user's choice) |

## 1. Why

Shravya reads with the phone's own voices. They are fast and work
everywhere, but many sound robotic, above all in Indian languages. People
listen for hours, so the voice matters more than almost anything else.

The voice trial (2026-12-13, [README](../../tools/voice_bench/README.md))
showed that natural voices made for Indian languages can run **on the
phone**, offline, with nothing sent anywhere:

| Voice family | Languages | Speed on the Nord | Size | Licence |
|---|---|---|---|---|
| **AI4Bharat RASA** | Bengali, Kannada, Malayalam, Marathi, Punjabi, Tamil, Telugu (and Assamese, Bodo, Dogri, Maithili, Nepali, Sanskrit) | 2.1 × speech | 80 MB | CC BY 4.0 |
| **Kokoro** | Hindi (2 female, 2 male) | 1.55 × speech | about 185 MB | Apache 2.0 |

Both run fast enough only in the versions compressed in the trial (only
the part that makes the sound, "static int8"); the published files were 2
to 4 times too slow. The user listened: the compressed voices sound the
same as the originals, and clearly better than the phone's.

## 2. Scope

**In:**
- **Natural voices** next to the phone's voices: Hindi from Kokoro; the
  RASA languages above that Shravya already offers (Bengali, Kannada,
  Malayalam, Marathi, Punjabi, Tamil, Telugu).
- **Voice packs:** the model files are not in the app; the person gets a
  pack for the languages they want (4.2, Q1).
- **Reading with a natural voice:** everything that works with the
  phone's voices today works the same: play, pause, speed, jumps, Go to
  and Return, the saved place, the sleep timer and its fade, background,
  lock screen, headset buttons, interruptions.
- **Hindi pronunciation** written for Shravya, so no GPL code ships (4.5).
- Credits and licences; the privacy policy and store answers updated.
- Android. iPhone keeps building (CI); natural voices on iPhone are
  checked in CI only, as before (Q6).

**Out:**
- Indian English, Gujarati, Odia, Urdu: no open voice is fast or good
  enough yet. The phone's voices stay for them.
- Voices in the cloud, voice cloning, AI features.
- Making the models ourselves (we use AI4Bharat's and Kokoro's, compressed).

## 3. Terms

- **Phone voice:** a voice of the phone's speech engine (today's voices).
- **Natural voice:** a voice Shravya runs itself, from a voice pack.
- **Voice pack:** the files for one voice family: the RASA pack (all its
  languages, 80 MB) or the Hindi pack (Kokoro, about 185 MB).
- **Speed factor:** seconds of speech the phone makes per second of work.
  Reading at speed *s* needs a speed factor above *s*.

## 4. Requirements

### 4.1 The voices offered

- The Voices tab lists natural voices first in each language that has
  them, marked "Natural", with the phone's voices after them.
- Names: plain and friendly, with the language and "female" or "male"
  (for example "Meera, Hindi, natural, female"). The model's own speaker
  codes never show.
- Voices per language, from the trial's lists:
  - Hindi (Kokoro): 2 female, 2 male.
  - RASA: Bengali F/M, Kannada F/M, Marathi F/M, Punjabi F/M; Malayalam,
    Tamil and Telugu female only.
- RASA's speaking style: one style for reading (Q4).
- A natural voice not yet on the phone shows "Get the voice pack (80 MB)"
  instead of a sample (4.2).
- The phone's voices stay the default until the person picks a natural
  one. A document's own voice (ST-12) can be a natural voice.

### 4.2 Getting a voice pack (Q1)

- One pack per family. The Voices tab and the document's voice card offer
  it where it helps ("A natural Tamil voice is available. Get it, 80 MB").
- The download shows its size and progress, can be cancelled, continues
  after a break, and is checked (size and checksum) before use. A broken
  or partial pack is never used.
- Packs are kept in the app's private storage, **not** in backups (like
  documents, ST-25).
- A pack can be removed in Settings, showing the space it frees.
- Not enough free space: say so before starting, with the space needed.

### 4.3 Reading with a natural voice

- **One more voice engine.** Reading (ST-13) talks to a voice engine
  through one interface. A natural engine is added beside the phone's; the
  rest of the app doesn't know which one speaks.
- **Made just ahead.** Speech is made one chunk ahead of where the person
  is listening, in the background, and played from Shravya itself. The
  first words start within **2 seconds** on the Nord (3.4).
- **The place:** the text view and the saved place follow the speech
  within a sentence. Natural voices don't report each word; the position
  inside a chunk is estimated from the time played.
- **Speed:** 0.5× to 2×, as today. If the phone can't make speech fast
  enough for the chosen speed (the speed factor is below the speed), it
  says so once and offers the highest speed that works, or the phone
  voice. Shravya measures the speed factor on the phone the first time a
  voice is used.
- **The sleep timer's fade** (ST-19) lowers the player's volume, sentence
  by sentence.
- **Background, lock screen, headset, calls** (ST-15): the sound comes
  from Shravya's own player, so these keep working; the silent sound is
  not needed for natural voices.
- **Memory:** making speech runs apart from the screen, and the model is
  released when reading stops.

### 4.4 Samples

- A natural voice's sample (ST-12) is made on the phone, from the same
  sample sentence in its language. A pack not on the phone has no sample
  yet; the button gets the pack.

### 4.5 Hindi pronunciation (Q2)

- Kokoro needs Hindi turned into sounds (phonemes). The trial used
  espeak-ng, which is **GPL**: shipping it would put the whole app under
  the GPL. sherpa-onnx removed it in version 2.0 for this reason.
- Shravya does this itself: a small Hindi-to-sounds step in Dart
  (Devanagari letters to Kokoro's sound symbols, with the rules for the
  silent "a", nasal sounds and joined letters), using sherpa-onnx 2.x with
  sounds passed in. English words inside Hindi text use Kokoro's English
  word list.
- It is checked against espeak-ng's output on a set of Hindi sentences on
  the PC (a development check only; espeak-ng is never shipped), and by
  ear.

### 4.6 Credits and licences

- The open-source licences screen (ST-27) lists Kokoro (Apache 2.0),
  AI4Bharat RASA (CC BY 4.0, with the credit it asks for) and sherpa-onnx
  (Apache 2.0).
- A natural voice's details say whose voice it is: "Voice by AI4Bharat,
  IIT Madras" or "Voice by Kokoro".

### 4.7 Privacy

- Reading with a natural voice sends nothing: it runs on the phone.
- How packs are downloaded changes the policy and the permission guard
  (Q1). The policy, `docs/store-privacy.md`, the app's copy and
  `allowed_permissions.txt` are updated in the same change.

## 5. Edge cases

| Case | What happens |
|---|---|
| The pack is removed while a document uses its voice | The phone voice for that language reads instead, with the ST-12 "missing voice" note and "Get the voice pack" |
| Too little memory (the phone closes the maker) | Reading pauses at the place, says the natural voice stopped, offers the phone voice |
| The phone gets hot and slows down mid-listening | The buffer runs low: reading waits a moment rather than skipping; if it keeps happening, the speed note (4.3) |
| Text in another script inside a document (English words in Tamil) | The natural voice skips letters it has no sounds for. Hindi reads English words with Kokoro's word list (4.5) |
| Numbers, dates, symbols | Read as today's cleanup leaves them; digits spelled out by the pronunciation step for Hindi; RASA reads digits it knows |
| A very long sentence | Chunks stay at most 400 letters (ST-13), so the wait stays short |
| Download stopped (no network, app closed) | It continues from where it stopped next time |
| A phone with less than 4 GB of memory | Kokoro (about 850 MB while reading) may be too heavy: measured on the Pixel and, if needed, hidden on small phones (Q5) |

## 6. Checks and thresholds

- On the **Nord** and the **Pixel 10a**, with the release build:
  - speed factor at least **1.5** for Hindi (Kokoro) and **2.0** for RASA
    at 1× (the trial's numbers);
  - first words within **2 s** of Play;
  - **30 minutes** of listening with the screen off: no gaps longer than
    1 s, the battery use is recorded;
  - memory while reading recorded.
- The Hindi pronunciation matches espeak-ng's sounds on at least 95% of
  the words in a 200-word test set, and the user finds it right by ear.
- The ST-08 accessibility checks on every new screen and button; TalkBack
  on the Nord.
- App size: the APK grows by the engine's libraries (about 30 MB for one
  phone type), not by the voices.
- Existing tests and goldens pass; reading with the phone's voices is
  unchanged.

## 7. Errors

| Problem | Message |
|---|---|
| Download failed | "Couldn't get the voice pack. Try again." (keeps what was downloaded) |
| Not enough space | "This voice pack needs 185 MB. Free up some space and try again." |
| Pack damaged | "The voice pack is damaged. Get it again." (removes it) |
| The natural voice stopped | "The natural voice stopped. Reading with the phone's voice." |

## 8. Acceptance criteria

1. Natural voices for Hindi, Bengali, Kannada, Malayalam, Marathi,
   Punjabi, Tamil and Telugu show in the Voices tab, with samples once the
   pack is on the phone.
2. A voice pack can be got, cancelled, resumed, checked and removed;
   packs are not in backups.
3. Reading with a natural voice does everything reading does today (4.3),
   on the Nord and the Pixel, screen off included.
4. Hindi uses Shravya's own pronunciation step; no GPL code is in the app.
5. Credits, licences, the privacy policy and store answers are updated.
6. The checks in section 6 pass.

## 9. Open questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | How do voice packs reach the phone? (a) Download inside the app: needs internet permission, used only for this; (b) Google Play downloads them (asset packs): no internet permission, but only for store installs, not test builds; (c) the person downloads a pack file and imports it, like a document: no internet, but clumsy | **(a), internet used only to download voice packs,** from the project's GitHub releases. It works for test builds, the store and iPhone with one way. The promise becomes: "Your documents never leave your phone. Shravya goes online only to download a voice pack you ask for." The host sees the download, as any website does; nothing about the person or their documents is sent. If you prefer to keep "no internet at all", choose (b) for the store and (c) for test builds. |
| Q2 | Hindi pronunciation: our own step, or accept GPL (espeak-ng)? | **Our own step.** Hindi spelling is regular; the rules are well known; it keeps the app free of the GPL and lets us use the current sherpa-onnx. Risk: some words sound wrong at first; the test set and listening catch most. |
| Q3 | Where do the packs live? | **GitHub releases of this repo,** as files attached to a "voices-1" release (asked first). Free, public, and our compressed files carry the original credits and licences. |
| Q4 | RASA style for reading: plain (ALEXA) or book narration (BOOK)? | **Book** as the default, as it is made for reading aloud; the samples let the person hear it. (You heard both: if plain sounded better, say so.) |
| Q5 | Kokoro on phones with little memory? | Measure on the Pixel 10a first; decide then. Compressing Kokoro's text part (next step from the trial) would also cut memory. |
| Q6 | iPhone? | **Build it, don't promise it.** The engine runs on iOS too, but it can't be tried on an iPhone here. Natural voices show on iPhone only after someone tries them on one. |
| Q7 | Default voice for a language once a pack is on the phone? | **Natural, if the phone is fast enough** (measured, 4.3); the person can always pick the phone voice. |
