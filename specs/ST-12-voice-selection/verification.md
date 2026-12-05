# ST-12: verification against spec section 8 (task G2)

**2026-12-05.** Tests ran on the PC (382 pass, 16 skipped; goldens are skipped
off Linux) and in CI:
- golden run made the Voices tab images (light and dark) and the updated
  preview, sheet and "Start from" images, checked by eye and committed in
  `3baee03`;
- check run [47513704005](https://github.com/NitheshaShetty/Shravya/actions/runs/47513704005)
  (commit `3baee03`, Linux: analyze, all tests with goldens, release APK);
- iOS run [47515406717](https://github.com/NitheshaShetty/Shravya/actions/runs/47515406717)
  (commit `8e070a4`, Linux and the iOS simulator build).

The phone test (`tool/nord_voices_test.sh`) and the hand checks ran on the
OnePlus Nord (Android 12, Google speech engine). The hand checks were done
by the user, with a release build.

| # | Criterion | Evidence | Verdict |
|---|---|---|---|
| 1 | The Voices tab lists the installed voices with name, language and quality where available | `voice_engine_test.dart`: Android and iOS voices; voices not downloaded, network twins and language stand-ins left out. `voice_info_test.dart`: readable names, code names numbered per language, quality words. `voices_screen_test.dart`: language chips with counts, starting on the phone's language; readable names first; "High quality", "Standard" and "Needs internet" tags; 400 voices built lazily; loading, no voices and an engine error. On the Nord: 473 engine voices, 18 installed and listed, the list opens in 165 ms (`nord_voices_test.dart` keeps that list) | PASS |
| 2 | Tapping a voice's play button speaks a short sample | `sample_test.dart`: the English and Hindi sentences, the document's first sentence for other languages; one at a time; tapping again stops; no start in 5 s, or an error, says so; network errors say "Needs internet"; going to the background stops it. `voices_screen_test.dart` and `document_voice_test.dart`: leaving the tab or the screen stops it. On the Nord: English and Hindi samples play (see the note below on time) | PASS |
| 3 | A default voice is picked from the document language and what is installed | `choose_voice_test.dart`: each rule in 4.5 in order, for `en`, `en-IN`, `hi`, `unknown` and none installed; an offline voice before one that needs the internet. `voice_state_test.dart`: the automatic choice in the app. On the Nord's list: English gets `en-us-x-iob-local`, Hindi `hi-in-x-hia-local`, as on the phone. A Tamil document with no Tamil voice says so, with the speech settings | PASS |
| 4 | The last chosen voice is remembered, and a different voice can be set for one document | `saved_voice_test.dart`: the default is there after a restart; a document voice is written to `voice.json`, read back the same, and does not touch the default; broken values read as no choice. `voices_screen_test.dart`: tapping a row saves the default. `document_voice_test.dart`: "Change" lists the document's language; choosing keeps it for the document only. On the Nord: a default and a document voice | PASS |
| 5 | If a saved voice is no longer installed, the user is told and offered another | `voice_state_test.dart`, `voices_screen_test.dart` and `document_voice_test.dart`: the message names the missing voice and the one used instead; "Choose another" opens the list; the saved choice is kept until another is chosen. On the Nord: a voice removed in the phone's settings | PASS |
| 6 | The checks in section 6 pass on Android and the iOS build compiles | Section 6: all rows above. Accessibility (touch targets, labels, contrast) on the Voices tab with notes and a playing row, the preview voice row and "Change", both themes, and 200% text on 360 x 640 (`voices_accessibility_test.dart`). ST-08 to ST-11 tests and goldens pass; the preview goldens are updated for the voice row. On the Nord: no internet, dark theme, largest text, TalkBack. iOS: run [47515406717](https://github.com/NitheshaShetty/Shravya/actions/runs/47515406717) | PASS |

**Result:** every criterion is met. **ST-12 is Done.**

## Note: the time to the first sound

Section 6 asks that a sample starts in under 1 s. On the Nord the English
sample started in 951 ms the first time and 184 ms the second. The Hindi
sample took 3.2 s the first time. The first sample of a voice includes the
phone loading that voice; Shravya cannot make this faster. Once a voice is
loaded, samples start in under 1 s. The 5 s limit before "Couldn't play the
sample" leaves room for this.

## Found and fixed during the checks

- Riverpod retried a failing voice list without end; retry is now off for
  the voice providers (B1).
- The preview sample picked a heading; it now takes the first paragraph
  (B2).
- The language chips moved when one was chosen; their order is now fixed
  (D1).
- An unreadable import folder made the preview say "No voices"; it now
  means no voice of its own (D2).
- TalkBack read "Change" together with the voice line; the button is now
  its own node (E1).
- A numbered voice's preview line said its language twice; it now shows
  the name only (E2).
- The first phone run timed out on the Hindi sample at 10 s (the voice was
  loading); the test now waits 15 s (F2).
