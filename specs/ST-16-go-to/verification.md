# ST-16: verification against spec section 8 (task F2)

**2026-12-06.** The tests ran on the PC (608 pass; goldens are left out
off Linux) and in CI:
- `app` run [47623142521](https://github.com/NitheshaShetty/Shravya/actions/runs/47623142521)
  (commit `daafa7d`; Linux: analyze, all tests with goldens, release APK);
- iOS run [47624103075](https://github.com/NitheshaShetty/Shravya/actions/runs/47624103075)
  (commit `76794bc`; Linux and the iOS simulator build).

The hand checks (E2) were done by the user on the OnePlus Nord (Android 12)
with a release build, TalkBack included. The Pixel 10a was not checked,
and nothing was tried on an iPhone (no Mac or iPhone here).

| # | Criterion | Evidence | Verdict |
|---|---|---|---|
| 1 | "Go to" in the player opens the section list and a page field, checked as in ST-11 | `go_to_sheet_test.dart` (11): the button before anything was played; the sheet's title and both tabs, Section first; tapping a section goes there; the section being read marked "Now" (and "now playing" to a screen reader); a long list opens with it in view; the Page tab's range, hint and button; bad pages give "Enter a page from 1 to 12" with the button off; Done goes too; a page with no text; no sections (Page tab only, ST-11's line); closing changes nothing. ST-11's tests still pass. `go_to_accessibility_test.dart`: both tabs in both app themes, 200% text on 360 x 640. Goldens `go_to_section_*`, `go_to_page_*`. By hand on the Nord (E2) | PASS |
| 2 | A jump moves reading to the section or page, playing or paused | `go_to_test.dart` A3 (13): a section and a page while playing; a page with no text (the next page, with the note), playing and paused; paused (the place moves to the first spoken text, still paused); not started; finished; the sentence being read (nothing happens); inside a "Section only" scope (it stays); outside "Section only" and a page range (read from the target to the end); the whole document. `chunk_feed_test.dart`: starting on a block that is not spoken. By hand on the Nord (E2) | PASS |
| 3 | After a jump, "Return to where you were" is offered for 30 seconds of listening, and goes back there | `go_to_test.dart` B1 (9, short window): opens on where you were; closes after its playing time; paused time does not count; a second jump keeps the first place and starts again; Forward 15 keeps it; the end and a new document close it; Return while playing (the scope comes back) and while paused. `go_to_sheet_test.dart` C2 (5): the banner after a jump; one live item for a screen reader; Return goes back and the banner goes; the banner goes after its time; no banner before anything was played. Golden `player_banner_*`. By hand on the Nord (E2): the banner going after 30 s, staying while paused; TalkBack | PASS |
| 4 | A jump does not change the resume position until you keep listening at the new place | `go_to_test.dart` B2 (5): follows reading with no window; stays at where you were during it; moves to the reading position after the time; Return; Stop during the window keeps where you were until reading starts again | PASS |
| 5 | Section 6 on Android; the iOS build compiles | All the rows above. Accessibility (ST-08 set) on the player with the banner and on the sheet, both app themes, 200% text. ST-08 to ST-15 tests and goldens pass (the 4 player goldens changed for the new button, checked by eye). iOS: run [47624103075](https://github.com/NitheshaShetty/Shravya/actions/runs/47624103075) | PASS |

**Result:** every criterion is met on the Nord, and the iOS build
compiles. **ST-16 is Done.** The Pixel was not checked, and iOS was only
built.

## Found and fixed during the work

- ST-13's feed found nothing when started on a block that is not spoken (a
  page's header, or a page with no text). It now starts at the first
  spoken text after it.
- A page jump while paused left the place on the page's header, so the
  player named the section before, and a page with no text stayed on that
  page. A paused page jump now moves to the first spoken text and gives the
  "skipped" note itself.
- The spec says a Stop during the window keeps "where you were" as the
  resume position; the plan had no place for it. Go to now keeps it (no
  banner) until reading starts again.

## Notes

- **Flutter's contrast check** misread the sheet's small light text on the
  dark background: the range and the page message (3.67 and 4.36; the real
  colours are about 16:1 and 10:1), and differently on Windows and Linux.
  The sheet uses 15 px for both. The Page tab is checked with the field
  unfocused, and the message state checks targets and labels only; every
  colour pair is checked one by one.
- **The listening time is real time** (a `Stopwatch`). A 300 ms window
  failed once in a widget test under the full suite's load, so the widget
  tests use 30 s and only "goes after its time" uses 300 ms. The unit tests
  still use 300 ms; if one fails on a slow machine, give the controller a
  clock tests can set.

## Follow-ups

- The app icon is still Flutter's default (from ST-15).
