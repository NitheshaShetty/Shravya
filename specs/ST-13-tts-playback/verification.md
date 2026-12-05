# ST-13: verification against spec section 8 (task G2)

**2026-12-05.** Tests ran on the PC (444 pass, 18 skipped; goldens are skipped
off Linux) and in CI:
- golden run 47525415274 made the listening bar images (`reading_light`,
  `reading_dark`) and the updated preview, sheet and "Start from" images,
  checked by eye and committed in `358525c`;
- check run 47526194076 (commit `358525c`, Linux: analyze, all tests with
  goldens, release APK);
- iOS run [47527590165](https://github.com/NitheshaShetty/Shravya/actions/runs/47527590165)
  (commit `2ada455`, Linux and the iOS simulator build).

The phone tests (`tool/nord_reading_probe.sh`, `tool/nord_reading_test.sh`)
and the hand checks ran on the OnePlus Nord (Android 12, Google speech
engine). The hand checks were done by the user, with a release build,
TalkBack included.

| # | Criterion | Evidence | Verdict |
|---|---|---|---|
| 1 | Text is fed to the engine in sentence-aligned chunks, with no audible gaps | `speech_chunk_test.dart`: every chunk ends at a sentence end or a cut point; at most 400 characters; within one block; `।` and abbreviations; long sentences cut at `, ; :` then a space; joined chunks equal the spoken text exactly, for the corpus PDF, DOCX and TXT. `chunk_feed_test.dart`: one page at a time, paragraphs over a page break, the scope end. `reading_controller_test.dart`: 3 chunks queued ahead. On the Nord: 28 gaps between chunks, longest 13 ms, median 3 ms (limit 150 ms); no gaps heard in the hand check | PASS |
| 2 | The position (block, offset, page, section) is updated at least every sentence | `reading_controller_test.dart`: the position moves at each chunk start, each sentence and each word event, with block, offset, page and section right; late events from a stopped run are dropped. `listening_bar_test.dart`: "Page 1 of 12 · 1. Overview"; the text follows the block being read. On the Nord: word events for every chunk | PASS |
| 3 | Playback can start from any ST-01 position and stops at the end of the scope | `reading_controller_test.dart`: each ST-11 scope kind starts at its resolved start and stops after its end block; `startFrom` a mid-sentence position starts at that sentence; pause and resume repeat at most one sentence; stop goes back to the scope's start; "Finished pages 1 to 3." and "Play again". On the Nord: a section only and a page range | PASS |
| 4 | Speed is adjustable from 0.5x to 2.0x | `speed_test.dart`: the 7 steps, the Android and iOS rates, kept after a restart, an odd kept value reads as the nearest step. `reading_controller_test.dart`: a change restarts the current sentence; a burst of changes restarts once. `listening_bar_test.dart`: the menu, and the voice row shows "· 1.5x". On the Nord: every speed, by ear | PASS |
| 5 | Pages with no text are skipped, and the user is told | `chunk_feed_test.dart` and `reading_controller_test.dart`: skipped pages at the start (from ST-11) and in the middle, as one page or a run. `listening_bar_test.dart`: "Page 2 has no text. Skipped." in a live region. On the Nord: a page with no text | PASS |
| 6 | The checks in section 6 pass on Android and the iOS build compiles | Section 6: all rows above. Start: Play to speech 250 ms for 10 pages and 248 ms for 1,000 pages (limit 1 s; within 20%). Scrolling while reading: 1,137 frames, 95th percentile 7.7 ms build and 9.6 ms raster, reading went on. Accessibility (touch targets, labels, contrast) on the bar in every state and the speed menu, both themes, and 200% text on 360 x 640 (`reading_accessibility_test.dart`). ST-08 to ST-12 tests and goldens pass; preview goldens updated for the bar and the speed. On the Nord: a Hindi document, a sample while reading, the background, dark theme, largest text, TalkBack. iOS: run [47527590165](https://github.com/NitheshaShetty/Shravya/actions/runs/47527590165) | PASS |

**Result:** every criterion is met. **ST-13 is Done.**

## Note: the time to the first sound

The first Play after the app starts took 2.0 s on the Nord. That includes
the phone loading the voice, as in ST-12; Shravya cannot make it faster.
Once the voice is loaded, speech starts about 250 ms after Play.

## Found and fixed during the checks

- The listening bar was planned in the preview's header; it scrolled away
  as the text followed the reading, and Pause went with it. It is now
  pinned under the text (D1).
- The bar was not full width at first; a picture of the screen showed it
  (D1).
- The contrast check misread text touching the bar's border; the test now
  scrolls the text clear first (D1).
- TalkBack could not tap the relabelled Pause, Resume and Stop buttons;
  they now keep their tap action (E1).
- The first phone run compared a second Play on an open document with a
  freshly opened 1,000-page one, and failed the 20% check (154 against
  294 ms); both starts now come from a freshly opened document (F2).
