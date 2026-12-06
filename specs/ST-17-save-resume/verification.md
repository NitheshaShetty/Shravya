# ST-17: verification against spec section 8 (task F2)

**2026-12-06.** CI: `app` run [47631537606](https://github.com/NitheshaShetty/Shravya/actions/runs/47631537606)
(commit `1632c55`; Linux: analyze, all tests with goldens, release APK);
iOS run [47632300202](https://github.com/NitheshaShetty/Shravya/actions/runs/47632300202)
(Linux and the iOS simulator build).

The hand checks (E3) were done by the user on the OnePlus Nord
(Android 12) with a release build, TalkBack included. The Pixel 10a was
not checked, and nothing was tried on an iPhone.

The tests ran on the PC: 678 pass (goldens are left out off Linux). One
ST-16 test that waits in real time ("the banner goes after its time of
listening") failed once under the full suite's load and passed when run
alone (the known timing flake, see ST-16's notes).

| # | Criterion | Evidence | Verdict |
|---|---|---|---|
| 1 | The place is saved on Pause, on going to the background, and while playing (4.2) | `place_saver_test.dart` (14, fake clock and timers, a store in memory): the first sentence at once; a new sentence within 2 s waits, then the newest is written (one timer); after 2 s at once; words inside one sentence write nothing; Pause, the app hiding, the end (`finished`), a failure; during a Return window the place you came from, with its scope; the window closing by time; Return; a failed write tried at the next trigger; the same place written once; nothing played, nothing written. `kept_document_test.dart` (13): files written whole (temporary file, then rename), bad files read as nothing. On the Nord, the kills in row 2 resumed from the saved place | PASS |
| 2 | After the app is killed and opened again, Play resumes within one sentence of where it was (4.3) | `start_test.dart` (6): the kept document opens as Ready with its "Start from" choice and voice; a choice that no longer fits; no kept document starts clean; a new import starts with the defaults. `resume_test.dart` (15): idle with the place after a restart; finished; Stop keeps the place; a new "Start from" clears it (and `place.json`); a choice while paused leaves it; Play resumes at the saved sentence with the saved scope; a scope that no longer fits (whole document); a place that no longer fits (moves, with the note); finished (the scope again from its start). `import_controller_test.dart` A2: Ready keeps it, a new import and Done remove it. **On the Nord (E2)**, release build, a 516-page PDF: `am force-stop` while playing, 10 of 10 resumed in the sentence on screen at the kill (a screenshot saved on the phone in the same command as the kill, compared with one 0.8 s after Play); `am kill` after Home and the headset's pause, 3 of 3; swiped away by the user, 10 of 10 | PASS |
| 3 | Home shows "Continue listening" with the section and page (4.4) | `continue_card_test.dart` (12): no document, no card; the heading, title and voice, above the import card; a saved place (section and page, progress 9/12); no sections; DOCX "of about"; TXT "Virtual page"; finished; before any Play (the document's start, the choice's start); Play resumes and opens the player, then Pause and Resume; tapping opens the preview; one screen-reader item, and Play on its own, both pressable. `continue_accessibility_test.dart` (5): ST-08 set in both app themes, 200% text on 360 x 640, the colour pairs. Goldens `home_continue_light`, `home_continue_dark` (written; images from E1). By hand on the Nord (E3), TalkBack included | PASS |
| 4 | The checks in section 6 pass on Android, and the iOS build compiles | Rows 1 to 3. ST-08 to ST-16 tests and goldens pass (CI run 47631537606; the 30 old goldens unchanged); the ST-13 Stop tests changed to the new rule (plan 7). iOS: run [47632300202](https://github.com/NitheshaShetty/Shravya/actions/runs/47632300202). The user's checks by hand on the Nord (E3) | PASS |

**Result:** every criterion is met on the Nord, and the iOS build
compiles. **ST-17 is Done.** The Pixel was not checked, and iOS was only
built.

## Found and fixed during the work

- On Windows, a test's temporary folder could not be deleted while a
  `ready.json` write was still running. `listenToTextPages` now waits for
  the write.
- The card's Play button first merged with the "Continue listening"
  heading into one screen-reader item, and neither the card nor the
  button could be pressed by a screen reader (`excludeSemantics` hid the
  taps). The button is now its own item, and both give their tap to the
  screen reader.

## Changed on purpose

- **Stop keeps the place** (ST-13 said Stop goes back to the scope's
  start). Agreed with the plan on 2026-12-06, so Play does the same with
  or without a restart.

## Notes

- `am kill` cannot kill Shravya while it plays in the background: the
  media service (ST-15) keeps it alive. A low-memory kill is most likely
  after a pause, when that service stops; that case was tested (3 of 3).

- In the dark theme, the card's colour is only a little darker than the
  page, so its edge is faint. In the light theme it stands out.
- The place line wraps to two lines beside the Play button on a 390 px
  phone ("4. Roadmap · Page 9 of / 12").

## Follow-ups

- The app icon is still Flutter's default (from ST-15).
