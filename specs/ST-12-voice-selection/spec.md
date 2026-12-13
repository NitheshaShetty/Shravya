# ST-12 · Voice selection and preview: Spec

| | |
|---|---|
| **Story** | [ST-12](../../docs/story.md#st-12--voice-selection-and-preview) |
| **PRD** | 8.4 (Voice selection), 9.5 (Voice selection screen); 8.5 (native TTS) for the engine |
| **Design** | [design/README.md](../../design/README.md): `Preview` (the voice row "Aditi · English (India)" above the play button), `Settings` ("Default voice"). There is no mockup of the Voices tab: it follows the app's existing cards and lists. |
| **Depends on** | [ST-08](../ST-08-app-shell/spec.md) (the Voices tab), [ST-10](../ST-10-text-preview/spec.md) (the preview), [ST-01](../ST-01-document-map-contract/spec.md) (the document language) |
| **Used by** | ST-13 (speech uses the chosen voice), ST-14 (the player shows the voice name), ST-18 (the library keeps each document's voice) |
| **Status** | Spec approved, 2026-12-05 |
| **Next** | tasks.md (plan drafted) |

## 1. Why

How a document sounds matters as much as what it says. People should hear
a voice before they listen to hours of it, and the app should pick a
sensible one on its own: an English voice for an English report, a Hindi
voice for a Hindi one. Shravya uses the phone's own voices (PRD 8.5), so
there is no cost per document. But phones differ in what is installed, so
the app has to list what is there and cope when a voice goes away.

## 2. Scope

**In:**
- The **Voices tab** lists the phone's installed voices with name,
  language and quality where the phone gives them, filtered by language.
- **Tap to hear** a short sample in that voice.
- **Choosing a voice:** the chosen voice becomes the default for new
  documents, and is remembered.
- **A voice per document:** the preview shows the document's voice and lets
  the user change it for this document only.
- **A default voice** picked from the document's language and what is
  installed.
- **A missing voice:** if a saved voice is no longer on the phone, the user
  is told and offered another.

**Out (later stories):**
- Reading the document aloud (ST-13). Here only the short sample plays.
- Playback speed (ST-13, ST-14). The mockup's "1.25x" in the voice row
  comes with the player.
- Custom and cloned voices, "Add new custom voice" (PRD 8.10, phase 2).
- Voices from a cloud provider. Only the phone's voices are listed.
- Downloading new voices inside the app. The app can open the phone's
  speech settings, where voices are installed (4.6).
- Switching voice inside a document when its language changes (PRD 8.7.1
  edge cases). One voice per document in ST-12.

## 3. Terms

- **Voice:** one voice of the phone's speech engine (Android Text-to-Speech,
  iOS speech synthesis). It has an id, a name and a language (a BCP 47 tag
  such as `en-IN`). Some phones also give a quality, and whether the voice
  needs the internet.
- **Document language:** the map's `language` (ST-01): `en`, `hi`, another
  BCP 47 tag, or `unknown`.
- **Default voice:** the voice chosen on the Voices tab. New documents use
  it when its language fits.
- **Document voice:** the voice one document will be read with.

## 4. Requirements

### 4.1 The Voices tab

- The tab replaces ST-08's placeholder. Title "Voices".
- A **language filter** at the top: the languages that have voices, each
  with its count ("English (India) · 6"). It starts on the phone's
  language. "All languages" shows every voice.
- Each voice is a row: **name**, **language** (in words, for example
  "English (India)"), and, where the phone gives them, **quality** ("High
  quality", "Standard") and **"Needs internet"**. The current default voice
  is marked "Default".
- Voice names: the phone's name when it is readable ("Aditi", "Samantha").
  Android often gives codes such as `en-in-x-ena-local`; these are shown as
  "English (India) voice 1", "voice 2" and so on, in a stable order.
- Many phones have hundreds of voices. The list is built lazily and stays
  smooth.

### 4.2 Hearing a sample

- Each row has a **play button** ("Hear Aditi"). Tapping it speaks a short
  sample in that voice, in the voice's language (see Q2). Tapping it again,
  or another row, stops the first sample.
- The row shows that it is speaking (the button becomes a stop button).
- The sample stops when the user leaves the screen or the app goes to the
  background.
- The sample is short: under 10 seconds.

### 4.3 Choosing the default voice

- Tapping a row (not its play button) makes it the **default voice**, with
  a short confirmation ("Aditi is now your default voice").
- The default is kept on the phone and is the same after the app restarts.
- Until the user chooses, there is no saved default: each document gets the
  automatic choice (4.5).

### 4.4 A voice per document

- The preview shows a **voice row** above the "Start from" card: the
  document voice's name and language, and "Change".
- "Change" opens the same voice list, filtered to the document's language,
  with the same samples. Choosing a voice there sets it **for this document
  only**; the default stays as it is.
- The document voice is kept in the import folder, next to `scope.json`
  (as ST-11 did for the scope; ST-18's library keeps the folder).
- A document with no voice of its own uses the default voice, or the
  automatic choice.

### 4.5 The automatic choice

When a document has no voice of its own, its voice is chosen like this:

1. The **default voice**, if its language matches the document language
   (same language, any region: `en-IN` matches `en`).
2. Otherwise, a voice in the document language: first one whose region
   matches the phone's region (`en-IN` on an Indian phone), then one that
   works without the internet, then the highest quality, then the phone's
   own default for that language.
3. If the document language is `unknown`, or no voice speaks it: the default
   voice, or the phone's default voice. The voice row then says "No [Hindi]
   voice on this phone" and offers to open the speech settings (4.6).

The choice is shown, not hidden: the voice row always names the voice.

### 4.6 No voices, or a missing voice

- **A saved voice is gone** (the user removed it, or changed the speech
  engine): the voice row, or the Voices tab, says "Aditi is no longer on
  this phone. Shravya will use [Priya] instead." with "Choose another".
  The saved choice is kept, so it comes back if the voice is installed
  again.
- **No voices at all, or no speech engine:** the Voices tab says "No voices
  were found on this phone." and offers **"Open speech settings"** on
  Android (the phone's Text-to-Speech settings). On iOS, it says where to
  find them (Settings, Accessibility, Spoken Content, Voices).
- The voice list is read again when the app comes back to the front, so a
  voice installed in the phone's settings shows up without a restart.

## 5. Edge cases

- **Many voices** (Google's engine lists several hundred): the language
  filter keeps the list short; "All languages" still scrolls smoothly.
- **Two voices with the same name:** the language tells them apart; if not,
  "voice 1", "voice 2".
- **A voice that needs the internet, while offline:** the sample fails. The
  row says "Needs internet. Try again when you're online." It is never the
  automatic choice when an offline voice exists.
- **The sample fails for another reason** (the engine is busy or crashes):
  "Couldn't play the sample." The row can be tried again.
- **Hindi documents:** Hindi voices come first in "Change". The sample is
  in Hindi.
- **The phone's language has no voice:** the filter starts on "All
  languages".
- **Pasted text and TXT:** the same as other documents; the language comes
  from ST-01.

## 6. Checks and thresholds

| Measure | Threshold |
|---|---|
| Voice list from a fake engine (names, codes, languages, quality, internet) | Rows and labels right (unit and widget tests) |
| Automatic choice | Each rule in 4.5, in order, with test voice lists: `en`, `en-IN`, `hi`, `unknown`, none installed |
| Default and document voice kept | Survive an app restart; the document voice is kept in the import folder and read back the same |
| Missing voice | Message and the replacement named; the saved choice kept |
| Sample | One at a time; stops on leaving and on going to the background |
| Real voices, Nord (Google engine) | All voices listed; the list opens in < 1 s and scrolls smoothly; a sample starts in < 1 s |
| Accessibility (ST-08 set), both themes, 200% text | Pass on the Voices tab, the voice row and "Change" |
| ST-08 to ST-11 tests and goldens | Still pass (the preview golden updated for the voice row) |

## 7. Errors

The lines in 4.6 and 5. Engine errors are never shown raw; they become one
of those messages.

## 8. Acceptance criteria

1. The Voices tab lists the installed voices with name, language and
   quality where available (4.1).
2. Tapping a voice's play button speaks a short sample (4.2).
3. A default voice is picked from the document language and what is
   installed (4.5).
4. The last chosen voice is remembered, and a different voice can be set
   for one document (4.3, 4.4).
5. If a saved voice is no longer installed, the user is told and offered
   another (4.6).
6. The checks in section 6 pass on Android and the iOS build compiles.

## 9. Open questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | Where is a document's voice changed? | **Decided 2026-12-05:** In the **preview**, with a voice row as in the mockup ("Aditi · English (India)"). The player (ST-14) can show it too later. |
| Q2 | What does the sample say? | **Decided 2026-12-05:** A fixed sentence in the voice's language, for English and Hindi ("Hello. This is how your documents will sound." and its Hindi). For other languages, the first sentence of the open document when it is in that language, otherwise the English sentence. **Changed 2026-12-12 (the user):** Tamil voices read English, so Bengali, Gujarati, Kannada, Malayalam, Marathi, Odia, Punjabi, Tamil, Telugu and Urdu got their own fixed sentence too. Tamil and Bengali checked on the Nord by the user, 2026-12-13. |
| Q3 | Voices that need the internet: show them? | **Decided 2026-12-05:** **Show them**, tagged "Needs internet", but never the automatic choice when an offline voice exists. Shravya is meant to work offline. |
| Q4 | Which languages does the Voices tab start with? | **Decided 2026-12-05:** The phone's language, with a filter for the others. Listing only English and Hindi would hide voices people may want. |
| Q5 | Does the app choose a voice for the user before they open the Voices tab? | **Decided 2026-12-05:** **Yes** (4.5), and it says which one in the preview. Nobody has to visit the Voices tab to start listening. |
