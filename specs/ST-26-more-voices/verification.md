# ST-26: verification against spec section 8 (task D1)

**2026-12-13.** CI: `app` run [49077841773](https://github.com/NitheshaShetty/Shravya/actions/runs/49077841773)
(commit `0f78b51`; Linux: analyze, all tests with goldens, release APK);
iOS run [49079347282](https://github.com/NitheshaShetty/Shravya/actions/runs/49079347282)
(Linux and the iOS simulator build, same commit).

The hand checks (C2) were done by the user on the OnePlus Nord
(Android 12) with a release build, TalkBack included. The Pixel 10a was
not checked, and nothing was tried on an iPhone.

The tests ran on the PC: 915 pass (goldens are left out off Linux).

| # | Criterion | Evidence | Verdict |
|---|---|---|---|
| 1 | The Voices tab and "Change" tell people they can get more voices, and how (4.1) | `voices_screen_test.dart` (6 new): the line below the last row; "All languages" and another filter; the screen reader label; the iPhone wording with no button; not while loading or with no voices. `document_voice_test.dart`: "Change" ends with it. Goldens `voices_more_*`; `voices_*` changed. On the Nord by hand, TalkBack too | PASS |
| 2 | On Android, the button opens the engine's download screen, or the speech settings if that fails (4.2) | `get_voices_test.dart` (7): the download screen of the engine's own package; the settings when there is none, when the engine is unknown, or when the check fails; nothing and no crash when no screen opens. `flutter_tts_engine_test.dart` (3 new): the engine's name, null on iOS. On the Nord: Google's "Install voice data" screen opened | PASS |
| 3 | A document in a language with no voice offers "Get a [language] voice" (4.3) | `document_voice_test.dart`: "Get a Tamil voice" calls the opener; "No voices" reads "Get voices". Golden `preview_get_voice_*` | PASS |
| 4 | A voice downloaded meanwhile shows up on return, and a waiting document uses it (4.4) | `document_voice_test.dart` (4 new): the waiting Tamil document picks up the new voice and the message goes; nothing downloaded, nothing changes; a voice chosen for the document is kept; the Voices tab shows the new language. On the Nord: Kannada, downloaded from Google's screen, showed on return and its sample speaks Kannada | PASS |
| 5 | The checks in section 6 pass on Android, and the iOS build compiles | Rows 1 to 4. Accessibility: the ST-08 set at the end of the tab and of "Change", light and dark; 200% on 360 x 640; the button is 48 high | PASS |

**Result:** every criterion is met on the Nord, and the iOS build
compiles. **ST-26 is Done.** The Pixel was not checked, and iOS was only
built.

## Notes

- No new code was needed for 4.4: the voice list is read again when the
  app comes back, and the document's voice is worked out from it.
- Android 11 and later only let the app check for the download screen if
  the manifest's `<queries>` lists its action.
