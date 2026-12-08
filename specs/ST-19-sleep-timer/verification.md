# ST-19: verification against spec section 8 (task E1)

**2026-12-08.** CI: `app` run [48101760702](https://github.com/NitheshaShetty/Shravya/actions/runs/48101760702)
(commit `ab04970`; Linux: analyze, all tests with goldens, release APK);
iOS run [48103592473](https://github.com/NitheshaShetty/Shravya/actions/runs/48103592473)
(Linux and the iOS simulator build, same commit).

The hand checks (D3) were done by the user on the OnePlus Nord
(Android 12) with a release build, TalkBack included. The Pixel 10a was
not checked, and nothing was tried on an iPhone.

The tests ran on the PC: 887 pass (goldens are left out off Linux).

| # | Criterion | Evidence | Verdict |
|---|---|---|---|
| 1 | The sheet offers 15, 30, 45 and 60 minutes, the end of the section, and a custom time (4.2) | `sleep_sheet_test.dart` (13): a tap sets it and closes the sheet; the choice is marked; Turn off; no End of section without sections; Custom (limits, message, keyboard Done). Goldens `sleep_sheet_*`, `sleep_custom_*`. On the Nord by hand | PASS |
| 2 | The player shows the time left (4.1) | `sleep_sheet_test.dart`: the button before Play, counting down, with the player closed; its screen reader label. Golden `sleep_player_*`. On the Nord by hand | PASS |
| 3 | A time timer fades the voice and stops reading, with the screen locked too (4.3, 4.4). A section timer stops at the end of the section (4.5) | `sleep_timer_test.dart` (12, fake time): counts only while reading; the fade's volumes; the cut at 15 s; a pause, a new time and Turn off during the fade; off after Stop, the end, or closing the document. `sleep_reading_test.dart` (11): the fade, and the section's end (next section already queued, after a Go to, the last section). `flutter_tts_engine_test.dart` (2 new): the volume. **On the Nord, screen locked, 2 minutes (D2):** 5 of 5, stopped 3.1, 0.1, 0.4, 4.6 and 2.2 s after the time. By hand too | PASS |
| 4 | The place is saved, and Play goes on from it (4.4, 4.5) | `sleep_reading_test.dart`: paused where the fade began, or at the next section; Play goes on from there at normal volume. A pause saves the place (ST-17's tests). Play after the timer, on the Nord by hand | PASS |
| 5 | The checks in section 6 pass on Android, and the iOS build compiles | Rows 1 to 4. Accessibility: the ST-08 set on the player, the sheet and Custom, light and dark, and 200% on 360 x 640. Goldens: six new; the six older player ones changed for the new button | PASS |

**Result:** every criterion is met on the Nord, and the iOS build
compiles. **ST-19 is Done.** The Pixel was not checked, and iOS was only
built.

## Notes

- The fade goes in steps, one for each sentence: the speech engine takes a
  new volume only with the next text.
- When the fade begins, reading restarts at a sentence start, so the engine
  gets one sentence at a time.
