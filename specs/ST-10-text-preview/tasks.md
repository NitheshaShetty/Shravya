# ST-10 · Extracted text preview: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) (approved 2026-12-04) |
| **Plan** | [plan.md](plan.md) (approved 2026-12-04) |
| **Status** | Done, 2026-12-04 (iOS build passed with ST-08 H4). See [verification.md](verification.md). |

Work top to bottom. Each task ends with a **Check** that must pass before
ticking it. Commit after each group with the message prefix `ST-10:`.

**Pushing:** ST-10 pushes are asked first and batched (`[skip ci]` on all
but the last). Document-only pushes use no CI minutes.

**(you)** marks steps that need you: a phone or a judgement call.

---

## A. Package (plan 2)

- [x] **A1. `super_sliver_list`** in `app/pubspec.yaml`.
  - **Check:** `flutter analyze` clean; all app tests pass; the debug APK
    builds. If it doesn't build, use the fallback (plan 7) and note it here.
  - **Done 2026-12-04:** version 0.4.1. It uses only Flutter's widgets and rendering libraries (no Material, which moved out of the SDK), so it builds with Flutter 3.50.1. Analyze clean, 184 tests pass, debug APK builds.

## B. Data (plan 3.1 to 3.3)

- [x] **B1. Spoken words:** `StoreSink` adds up the words of body blocks;
  `ImportReady` carries the count.
  - **Check:** tests: the fake reader's count; real reading of the corpus
    PDF, DOCX and TXT gives the same count as adding up the body blocks in
    their chunks.
  - *2026-12-04:* done. The sink counts while it writes, so the preview
    never reads the whole document. The corpus PDF, DOCX and TXT counts
    match the chunks on disk.
- [x] **B2. Header text:** pages by kind (PDF, approx., virtual), sections
  (left out when 0), listening time at 150 words a minute with spec 4.2's
  rounding.
  - **Check:** unit tests for each kind, no sections, 0 words, 59 s, 59 min,
    1 h, 3 h 10 min, 3 h 12 min (rounds to 3 h 10 min).
  - *2026-12-04:* done, in `lib/src/preview/listening_time.dart`. 59.6 min
    shows "approx. 1 h" (rounded to 5 minutes once it reaches an hour).
- [x] **B3. `ChunkCache` and `PreviewDocument`:** page → chunk, reading off
  the screen thread, at most 4 chunks kept, a broken chunk reported for its
  pages only.
  - **Check:** unit tests in a temp folder: right blocks per page across
    chunk edges; reads only what is asked; keeps 4; broken and missing chunks.
  - *2026-12-04:* done, in `lib/src/preview/preview_document.dart`. The
    cache tells its listeners when a chunk arrives, so the list can rebuild
    just those pages. A broken chunk is remembered as broken, not read again.
- [x] **B4. Start point:** a position from a block, written to `start.json`.
  - **Check:** the written file passes the ST-01 position schema; block,
    page, section and fingerprint match the map.
  - *2026-12-04:* done, in `lib/src/preview/start_point.dart`. Only body
    blocks can be chosen. A bad `start.json` reads as "no start yet".

## C. Strings

- [x] **C1. New strings:** header line parts, page labels, role labels,
  switch, sheet, "Starts at page N", "Starts at the beginning", the later
  note, "No text on this page", "This part couldn't be shown".
  - **Check:** `flutter gen-l10n`; no-literals test passes.
  - *2026-12-04:* done. Also a screen reader text for skipped blocks
    ("Header, skipped") and "Loading page N" for the placeholder.

## D. Screen (plan 3.4, 3.5)

- [x] **D1. Route and flow:** `/home/preview`; Ready opens it in place of
  the import screen; Back drops the import and goes Home.
  - **Check:** widget tests; ST-09 tests updated for the new flow.
  - *2026-12-04:* done. The import screen's Ready case is now one status
    line (seen for a frame). The ST-09 Ready test, golden and accessibility
    case are removed; the phone test now ends on the preview and uses Back.
- [x] **D2. Header and text:** header, skipped-pages note, page labels,
  block styles, placeholders while loading, "No text on this page", long
  blocks in pieces.
  - **Check:** widget tests for each block kind and page kind, and a
  2,000-page made-up document (only nearby pages built).
  - *2026-12-04:* done. In the 2,000-page test fewer than 12 pages are
    built at a time and at most 2 chunks are in memory.
- [x] **D3. Show skipped text:** muted and labelled by default; the switch
  hides them and keeps the paragraph at the top.
  - **Check:** widget tests: labels; hidden after the switch; the same
    block at the top before and after, both ways.
  - *2026-12-04:* done. The screen notes the top paragraph when the
    setting changes (the old layout is still on screen then), jumps to its
    page and then fine-tunes the scroll place. Checked near the switch and
    deep in a 60-page document.
- [x] **D4. Start listening from here:** the sheet, the marker, "Starts at
  page N", skipped blocks can't be chosen.
  - **Check:** widget tests: tap → sheet → choose → marker, header line and
    `start.json`; Cancel changes nothing; a skipped block opens no sheet; a
    second choice replaces the first.
  - *2026-12-04:* done. The start is shown at once and written to
    `start.json` after; a failed write keeps it for the session only.

## E. Quality checks (spec 6)

- [x] **E1. Accessibility and large text** on the preview and the sheet,
  both themes (the ST-08 set). Each paragraph is one screen-reader item with
  the hint.
  - **Check:** all pass.
  - *2026-12-04:* done (`test/preview/preview_accessibility_test.dart`).
    Found and fixed: one-line paragraphs were 40 px tall (now at least 48);
    table rows at 14 px failed the contrast check's sampling (now 15 px, as
    paragraphs); at 200% the sheet was cut off (now it can grow and scroll).
    The "Starts here" block uses the chip colour, not the orange highlight.
- [x] **E2. Goldens:** the preview (top of a PDF with a start point and
  skipped text) and the sheet, both themes; ST-09's Ready golden removed.
  - **Check:** made by CI in F1, checked by eye.
  - *2026-12-04:* test cases added and tried on Windows (look only);
    ST-09's two Ready goldens are deleted. The Linux images come in F1.
  - *2026-12-04:* images made by run 47256841416 and checked by eye; the
    other 8 images came out the same.
- [x] **E3. (you) Speed on the Nord:** an `integration_test` in profile mode
  opens the largest corpus document in the preview and flings through it.
  - **Check:** first page < 1 s; 95% of frames < 16 ms; memory < 150 MB more
    than at start.
  - *2026-12-04:* test ready, not yet run on the phone:
    `integration_test/preview_speed_test.dart`, run by
    `tool/nord_preview_speed.sh <device>` (`flutter drive --profile`; needs
    `flutter_driver`, added as a dev package). It flings down to the last
    page and prints `ST-10 E3 {...}` with the numbers.
  - *2026-12-04 (evening):* run twice on the Nord (LibreOffice guide, 516
    pages, 177 flings, about 12,700 frames, same numbers both times): first
    page 0.1 s; extra memory 6 MB; reached the end. Building a frame: 4.1 ms
    (95%); drawing it: 10.1 ms (95%). The full span from the screen tick to
    the end of drawing was 28 ms (95%), 12% of frames over 16 ms, worst 64 ms:
    it includes the wait between building and drawing. Decided with the user:
    the check is Flutter's usual one (building and drawing each < 16 ms for
    95% of frames); the full span is still printed. Smoothness by eye is
    part of F2.

## F. CI and phone

- [x] **F1. (you) Push, asked first;** goldens made by a hand-started run,
  checked and committed (as in ST-09).
  - **Check:** the `app` run is green.
  - *2026-12-04:* pushed (9c1a1a8, b5d2487). Goldens by run 47256841416
    (it cancelled the push run, which lacked them); run 47258365639 is green.
- [x] **F2. (you) On the Nord by hand:** a PDF, a DOCX, a TXT and pasted
  text in the preview; scroll a long one; the switch; choose a start point;
  dark theme, largest text, TalkBack.
  - **Check:** as the spec says. Screenshots sent to you.
  - *2026-12-04 (evening):* release build. Moby Dick TXT (549 virtual
    pages, 135 sections, approx. 23 h 40 min), DAM DOCX (about 17 pages),
    Taj Mahal Hindi PDF (10 pages), LibreOffice guide PDF (516 pages, empty
    page 1 shown and noted) and pasted text: headers and page labels right.
    Fast scrolling and dragging the scroll bar feel smooth; the switch keeps
    the paragraph in place; "Starts here" and "Starts at page 2" right;
    Cancel keeps the old start point; dark and light theme and the largest
    text size fine. **TalkBack not checked by hand** (the phone couldn't be
    used for it): labels and the hint are covered by the E1 tests; try it in
    ST-11's phone check.
  - Found and fixed: the pasted title was cut inside a word ("…17 crore o");
    it now ends after the last whole word with "…". The header line broke
    inside "23 h 40 min"; each part now keeps its words together.
  - Seen, not ST-10: Hindi PDF text has gaps inside words ("ता जमहल"). This
    is the known ST-02 risk (spec Q1), for a Hindi story if Hindi launches.

## G. Close

- [x] **G1. README** for `app/` (the preview); `CLAUDE.md` status.
  - **Check:** read through.
  - *2026-12-04:* done. The ST-09 import steps now end in the preview, and
    "Done" is gone from the README.
- [x] **G2. Verification** against spec section 8 in `verification.md`;
  story table updated.
  - **Check:** every criterion met, or (iOS) waiting with the date.
  - *2026-12-04:* done. Every criterion is met on Android; iOS waits for
    the ST-08 run after 2027-01-01. The fixes from F2 still need one Linux
    CI run after the push.
