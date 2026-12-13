# ST-26 · Get more voices: Spec

| | |
|---|---|
| **Story** | [ST-26](../../docs/story.md#st-26--get-more-voices) |
| **PRD** | 8.4 (Voice selection), 9.5 (Voice selection screen); backlog "more voices" (14) |
| **Design** | No mockup. It uses the Voices tab's existing rows and buttons. |
| **Depends on** | [ST-12](../ST-12-voice-selection/spec.md) (the Voices tab, the voice row, "Open speech settings") |
| **Status** | Done, 2026-12-13 ([verification](verification.md)) |
| **Next** | – |

## 1. Why

Shravya lists only the voices that are downloaded on the phone. A language
whose voice is not downloaded is not in the list at all, and nothing says
why. On 2026-12-13 the user looked for Kannada on the Nord, did not find
it, and could not tell that it had to be downloaded. A new user would think
Shravya does not speak Kannada.

The phone's speech engine can download many more languages for free. The
app should say so, and take people straight to the place where they can do
it.

## 2. Scope

**In:**
- A line in the Voices tab, and in "Change", that tells people they can get
  more voices, with a button.
- On Android, the button opens the speech engine's own voice download
  screen. On iPhone, the line says where to find more voices.
- The "No Kannada voice on this phone" message in the preview uses the same
  button.
- A newly downloaded voice shows up when the person comes back to Shravya,
  with no restart.

**Out:**
- Downloading voices inside Shravya. The engine does that.
- Listing the languages that could be downloaded (Q1).
- Cloud or AI voices (a later phase).
- Changing the speech engine.

## 3. Terms

- **Speech engine:** the phone's text-to-speech app, usually Google's on
  Android.
- **Download screen:** the engine's own screen for downloading voices. On
  Google's engine it is "Install voice data".

## 4. Requirements

### 4.1 The line in the Voices tab

1. Below the last voice in the list, a short line: **"Don't see your
   language?"**, and a button: **"Get more voices"**.
2. It shows with every filter, "All languages" too, so it is found
   wherever someone stops scrolling.
3. In "Change" (the voice list for one document), the same line and button
   show below the list.
4. To a screen reader, the button reads "Get more voices, opens your
   phone's speech settings".

### 4.2 What the button does

1. **Android:** it opens the speech engine's **download screen**.
2. If that screen cannot be opened (another engine, an old phone), it opens
   the phone's **text-to-speech settings**, as "Open speech settings" does
   now.
3. If neither can be opened, nothing happens and nothing breaks.
4. **iPhone:** there is no button, because an app cannot open that screen.
   The line reads: **"Don't see your language? Add voices in Settings,
   Accessibility, Spoken Content, Voices."**

### 4.3 The preview

1. When a document's language has no voice (ST-12 4.5, rule 3), the
   preview says **"No Kannada voice on this phone."** as it does now. The
   button under it reads **"Get a Kannada voice"** and does the same as
   4.2.
2. The "No voices were found on this phone." message in the Voices tab
   uses the same button, reading "Get voices".

### 4.4 Coming back

1. When the person comes back to Shravya, the voice list is read again
   (ST-12 4.6 already does this). The new language shows in the filter.
2. If a document was waiting for a voice in its language, the automatic
   choice runs again and picks the new voice. The "No Kannada voice"
   message goes away. A voice the person chose for that document is kept.

## 5. Edge cases

- **The download screen opens, but the person downloads nothing:** nothing
  changes in Shravya.
- **The download is still running when they come back:** the voice shows
  the next time they come back, once it is done.
- **A voice that needs the internet:** some languages are offered only as
  internet voices. They show tagged "Needs internet", as now.
- **Large text (200%) on a small screen:** the line and button wrap and are
  not cut off.

## 6. Checks and thresholds

| Measure | Threshold |
|---|---|
| The line and button (widget tests): Voices tab, each filter, "Change", Android and iPhone wording | As 4.1 and 4.2 |
| The button (unit tests, fake opener): download screen first, then speech settings, then nothing | As 4.2 |
| The preview (widget tests): "Get a Kannada voice"; the message goes after a voice appears | As 4.3, 4.4 |
| Coming back (unit test, fake engine): a new voice shows and the automatic choice picks it | As 4.4 |
| Accessibility (ST-08 set), both themes, 200% text on 360 x 640 | Pass on the Voices tab and the preview |
| Goldens | The end of the Voices list; the preview with "Get a Kannada voice" |
| On the Nord, by hand | "Get more voices" opens Google's download screen; Kannada downloaded there shows in Shravya on return; TalkBack |
| ST-08 to ST-19 tests and goldens | Still pass |

## 7. Errors

None shown. If the screen can't be opened, the button does nothing (4.2).

## 8. Acceptance criteria

1. The Voices tab and "Change" tell people they can get more voices, and
   how (4.1).
2. On Android, the button opens the engine's download screen, or the speech
   settings if that fails (4.2).
3. A document in a language with no voice offers "Get a [language] voice"
   (4.3).
4. A voice downloaded meanwhile shows up on return, and a waiting document
   uses it (4.4).
5. The checks in section 6 pass on Android, and the iOS build compiles.

## 9. Open questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | Should the list also name the languages that can be downloaded ("Kannada · Download")? | **Not now.** Google's engine reports them, but as hundreds of extra voices, and other engines don't. The line and button in 4.1 are enough. It can come later. |
| Q2 | Should the line also show at the top of the list? | **No, only at the end.** At the top it pushes the voices down for everyone. With a language filter the list is short, so the end is easy to reach. |
| Q3 | The story number | **ST-26.** ST-20 to ST-25 are already planned (backend and accounts). This one is small and fits before ST-20. |
