# ST-14: verification against spec section 8 (task F2)

**2026-12-05.** The tests ran on the PC (505 pass, 22 skipped; goldens are
skipped off Linux) and in CI:
- golden run 47533538639 made the four player images and updated
  `reading_*`, checked by eye and committed in `1a8e16e`;
- golden run 47535393163 made the Text images again after E2 changed the
  panel's edge, checked by eye and committed in `ac27a1a`;
- check run 47536729797 (commit `ac27a1a`; Linux: analyze, all tests with
  goldens, release APK);
- iOS run [47537385655](https://github.com/NitheshaShetty/Shravya/actions/runs/47537385655) (commit `ac27a1a`; Linux and the iOS simulator build).

The phone test (`tool/nord_player_test.sh`) and the hand checks ran on the
OnePlus Nord (Android 12, Google speech engine). The hand checks were done
by the user with a release build, TalkBack included.

| # | Criterion | Evidence | Verdict |
|---|---|---|---|
| 1 | Play/Pause, back and forward 15 seconds, previous and next section, speed, the current section and "Page X of N" | `player_screen_test.dart`: Play opens the player and Minimise keeps reading; the bar's "where" line opens it and Back closes it; each button calls its action; Play and Pause; the section buttons are off at the ends; a document with no sections; the speed menu and the notes; the lines ("Section 2 of 5", the name, "Page 3 of 12", "Section ends p. 5") follow the place; Stop in the More menu stops and closes. `player_actions_test.dart`: each jump, playing and paused; Forward past the end finishes; no place, nothing happens. On the Nord: every control by hand | PASS |
| 2 | A Text / Wave switch: Text highlights the sentence being read; Wave moves only while reading; the choice is kept | `player_screen_test.dart`: the highlight covers exactly the sentence being read and stays in view as reading moves on; the wave moves while playing and is still when paused; Wave first, and Text is kept. `player_actions_test.dart`: Wave first, a bad value reads as Wave, a choice is read back after a restart. On the Nord: both views, and the switch kept after closing the app | PASS |
| 3 | The Wave respects reduced motion | `player_screen_test.dart`: the wave never moves with reduced motion. On the Nord: "Remove animations" on, the bars stayed still | PASS |
| 4 | Works with the app in both themes; the player stays dark | Goldens `player_wave_light`, `player_wave_dark`, `player_text_light`, `player_text_dark`: all dark, the same in both. `player_accessibility_test.dart`: every state, both views, both app themes. On the Nord: the app light and dark | PASS |
| 5 | "15 seconds" is an amount of text and lands as 4.7 says | `jumps_test.dart` (23 tests): the distance follows the speed (225 characters at 1x, 113 at 0.5x, 450 at 2x); forward lands on the first stop at or after the point; back lands on the start of the sentence that holds the point; at least one sentence each way; pages with nothing spoken are not counted; the edges for each ST-11 scope kind; a scope of one sentence. Section moves: next, previous before and after 3 seconds, first and last section, no sections, a section starting mid-page or on an empty page, the edges. `player_actions_test.dart`: three quick taps go back 45 seconds with one restart. On the Nord: the voice reads 15.7 characters a second, so Forward 15 skipped 16.9 s of speech and Back 15 went back 17.7 s (limit 10 to 20 s) | PASS |
| 6 | The checks in section 6 pass on Android, and the iOS build compiles | Section 6: all rows above. Frames on the Nord (95th percentile, limit 16 ms): wave moving 4.0 ms build and 7.3 ms raster; text following 13.4 ms build and 7.7 ms raster. Accessibility (touch targets, labels, contrast) in every state, both views, both app themes, and 200% text on 360 x 640 (`player_accessibility_test.dart`; screen reader names, states and the switch; the player's colour pairs checked from the tokens). ST-08 to ST-13 tests and goldens pass (`reading_*` updated for the arrow on the "where" line). On the Nord: largest text, TalkBack. iOS: run [47537385655](https://github.com/NitheshaShetty/Shravya/actions/runs/47537385655) | PASS |

**Result:** every criterion is met. **ST-14 is Done.**

## Note: the reading rate

The plan guessed 15 characters a second at 1x. The Nord's voice reads 15.7,
so "15 seconds" is about 17 seconds of its speech: within the spec's 10 to
20. Other voices read at other rates; the spec chose a fixed rate (Q1) so
that a jump always lands in the same place.

## Found and fixed during the checks

- Making Play open the player broke the ST-13 bar tests, which expected to
  stay on the preview; they now close the player first (`playFromBar`).
- Flutter's contrast check reads every colour in a text's box, so it
  misread text under an open menu and the highlighted paragraph. Those two
  cases are checked as colour pairs from the tokens instead.
- The first phone run had 17.0 ms raster in the Text view. The panel's
  rounded clip was dropped (the text scrolls inside the panel's padding),
  and the panel and the wave got their own repaint boundaries: 7.7 ms (E2).
