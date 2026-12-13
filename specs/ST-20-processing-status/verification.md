# ST-20: verification against spec section 8 (task D1)

**2026-12-13.** CI: `app` run [49099783714](https://github.com/NitheshaShetty/Shravya/actions/runs/49099783714)
(commit `9d2c9d7`; Linux: analyze, all 1,028 tests with goldens, release
APK); iOS run [49101534798](https://github.com/NitheshaShetty/Shravya/actions/runs/49101534798)
(Linux and the iOS simulator build, same commit).

The hand checks (C2) were done by the user on the OnePlus Nord
(Android 12) with a release build, TalkBack included, using the 516-page
LibreOffice guide from the corpus. The Pixel 10a was not checked, and
nothing was tried on an iPhone.

The tests ran on the PC: 976 pass (goldens are left out off Linux).

| # | Criterion | Evidence | Verdict |
|---|---|---|---|
| 1 | Each import shows one plain status: Added, Reading, Ready, Failed or Cancelled (4.1) | `import_state_test.dart` (5): the new Cancelled state, which failures offer Try again. `import_controller_test.dart`: every path ends in one of the five. `import_screens_test.dart`: the words of each state | PASS |
| 2 | Reading shows the page and a bar (4.2) | `reading_progress_test.dart` (9): "Preparing document...", "Reading page 12 of 120", "Reading..." for text, the bar's value, the Library card; the screen reader hears only "Reading..." and 25, 50, 75 percent. Golden `import_reading_*`. On the Nord, TalkBack too | PASS |
| 3 | Cancel stops reading and offers Read again (4.3) | `import_controller_test.dart` (A2): Cancel keeps the copy and deletes what was read; Read again reaches Ready with no new pick, also straight after Cancel; Remove and a new pick delete the copy; Cancel at 11 moments never leaves a half document. `import_screens_test.dart`: "Reading cancelled.", Read again, Remove, Back. Golden `import_cancelled_*`. On the Nord | PASS |
| 4 | A failure that may not repeat offers Try again, which reads the kept copy without a new pick (4.4) | `import_controller_test.dart`: Try again after "Something went wrong" reaches Ready; the copy gone gives "Can't open this file"; no Try again for a locked file. `import_screens_test.dart`: Try again first for "Something went wrong" and "Not enough space", not for a locked file. Golden `import_try_again_*`. "Not enough space" can't be made safely on a phone: tests only | PASS |
| 5 | Reading that ends while the person is elsewhere says so, with Open or See why (4.5) | `away_test.dart` (7): Ready on another tab gives "Your document is ready." for 6 seconds, no jump to Home, Open goes to the preview; a failure gives "Couldn't read [name]." and See why; back on Home, Ready with Open; on the import screen, no message. On the Nord, TalkBack reads the message | PASS |
| 6 | The checks in section 6 pass on Android, and the iOS build compiles | Rows 1 to 5. Accessibility (`import_accessibility_test.dart`): the ST-08 set on the new states, light and dark, 200% on 360 x 640; the away message's tap targets, labels and 200%, and its colours from the theme (see notes). ST-08 to ST-19 and ST-26 tests and goldens pass | PASS |

**Result:** every criterion is met on the Nord, and the iOS build
compiles. **ST-20 is Done.** The Pixel was not checked, and iOS was only
built.

## Notes

- Reading is fast (about 120 pages a second on the Nord), so the time
  left and keeping an import the phone cut short were left out (spec Q2,
  Q3). Both come back with generated audio.
- Before this story, a document that became Ready while the person was
  on another tab pulled them back to Home. Now they stay, and the message
  offers Open.
- After Cancel the reader runs on for a moment and then clears its output.
  A new read now waits for it, so a quick Read again keeps its work.
- Flutter's contrast check misread the away message on a wrapped dark line
  (3.84; it reads the letters' soft edges as the text colour). As in ST-14,
  that check is left out there, and the message's colours are checked from
  the theme: 14.6:1 and 16.6:1 dark, 17:1 light.
- The golden run also failed an ST-18 Library test on a slow machine: it
  could read the place Play saves first. The test now waits for the place
  saved on stop. Test only.
