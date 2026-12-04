# ST-10: verification against spec section 8 (task G2)

**2026-12-04.** Tests ran on the PC (220 pass; 10 goldens skipped off Linux)
and in CI: golden run [47256841416](https://github.com/NitheshaShetty/Shravya/actions/runs/47256841416)
and check run [47258365639](https://github.com/NitheshaShetty/Shravya/actions/runs/47258365639)
(commit `b5d2487`, Linux: analyze, all tests with goldens, release APK). Speed
test (`integration_test`, profile build) and hand checks on the OnePlus Nord
(Android 12), release build.

The two small fixes from the hand check (commit `8e272bd`) pass on the PC
and in CI (run [47379094694](https://github.com/NitheshaShetty/Shravya/actions/runs/47379094694): Linux with goldens, and iOS).

| # | Criterion | Evidence | Verdict |
|---|---|---|---|
| 1 | Title, page count (approx. or virtual), sections, listening time | `listening_time_test.dart`: header lines for PDF, DOCX, TXT and pasted maps, no sections, rounding (under 1 min, to the minute, to 5 min from 1 h). `document_reader_test.dart`: spoken words counted while reading equal the chunks' sum on corpus files. On the Nord: Moby Dick TXT "549 virtual pages · 135 sections · approx. 23 h 40 min", DAM DOCX "about 17 pages", LibreOffice PDF "516 pages · 899 sections · approx. 15 h 50 min", pasted text "1 virtual page · less than 1 min" | PASS |
| 2 | Smooth scrolling on long documents, built lazily | `preview_document_test.dart`: only nearby chunks are read, at most 4 kept. `preview_screen_test.dart`: in a 2,000-page document fewer than 12 pages are built, at most 2 chunks in memory. On the Nord (LibreOffice guide, 516 pages, 177 fast flings to the end, run twice): first page **0.1 s** (limit 1 s); extra memory **6 MB** (limit 150 MB); building a frame **4.1 ms** and drawing it **10.1 ms** for 95% of frames (limit 16 ms). By hand: fast scrolling and dragging the scroll bar feel smooth | PASS |
| 3 | Skipped text marked and can be shown or hidden | Widget tests: role labels ("Header, skipped") and the muted colour; the switch hides them; the same paragraph stays at the top both ways, near the switch and deep in a 60-page document. On the Nord: the paragraph stays in place | PASS |
| 4 | Tap a paragraph, "Start listening from here", the start is kept | Widget tests: tap, sheet, choose, then "Starts here" and "Starts at page N"; Cancel changes nothing; skipped blocks open no sheet; a second choice replaces the first. `start_point_test.dart`: `start.json` passes the ST-01 position schema and matches the tapped block. On the Nord: "Starts here" and "Starts at page 2"; Cancel keeps the old start | PASS |
| 5 | Section 6 checks pass on Android; the iOS build compiles | Section 6: all rows above; accessibility guidelines (touch targets, labels, contrast) on the preview and the sheet, both themes, and 200% text on 360 x 640 (`preview_accessibility_test.dart`); ST-08 and ST-09 tests and goldens pass, with the ST-09 tests changed for the new flow; preview and sheet goldens checked by eye. On the Nord: dark and light theme, largest text size. iOS: the simulator build passed in run [47379094694](https://github.com/NitheshaShetty/Shravya/actions/runs/47379094694), 2026-12-04 (commit `f76468e`) | **PASS** |

**Result:** every criterion is met on Android. The story is Done once the
iOS build passes (with ST-08 and ST-09, after 2027-01-01).

**2026-12-04:** the iOS build passed (run [47379094694](https://github.com/NitheshaShetty/Shravya/actions/runs/47379094694)), after the repo went
public. Every criterion is met. **ST-10 is Done.**

**Not checked by hand:** TalkBack. The phone couldn't be used for it on the
evening of the check. Each paragraph's screen-reader text and its hint
("choose where listening starts") are checked by the E1 tests. Try TalkBack
in ST-11's phone check.

## Found and fixed during the checks

- One-line paragraphs were 40 px tall; they are now at least 48 px (E1).
- Table rows at 14 px failed the contrast check; they now use the paragraph
  size, 15 px (E1).
- At 200% text the sheet was cut off; it can now grow and scroll (E1).
- The pasted title was cut inside a word ("…17 crore o"). It now ends after
  the last whole word, with "…" (F2). This changes ST-09's naming rule
  slightly; the 60-character limit stays.
- The header line broke inside "23 h 40 min". Each part of the line now keeps
  its words together, so the line wraps between parts (F2).

## Changes to the spec and plan

- **Frame times (spec 6):** "95% of frames under 16 ms" is measured the way
  Flutter's own tools do: building and drawing each under 16 ms. The full
  span from the screen's tick to the end of drawing was 28 ms (95%), because
  it includes the wait between the two. It is still printed by the test.
  Decided with the user, 2026-12-04 (E3).
- **Ready:** the import screen's "Done" button (added in ST-09) is gone.
  Ready opens the preview, and Back drops the import (D1).
- **"Starts here" colour:** the soft chip colour, not the orange highlight,
  which was too loud for a paragraph (E1).

## Seen, not part of ST-10

- Hindi PDF text has gaps inside words ("ता जमहल" for "ताजमहल"). This is the
  known ST-02 risk (spec Q1): Devanagari from PDFs is measured, not required.
  If Hindi becomes a launch language, it needs its own story.

**2026-12-05:** TalkBack was checked on the Nord in ST-11's phone check,
on the preview paragraphs too: it passed.
