# ST-11 · Start from section, page or range: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) (approved 2026-12-04) |
| **Plan** | [plan.md](plan.md) (approved 2026-12-04) |
| **Status** | Tasks approved, 2026-12-04. Done, 2026-12-05. |

Work top to bottom. Each task ends with a **Check** that must pass before
ticking it. Commit after each group with the message prefix `ST-11:`.

**Pushing:** ST-11 pushes are asked first. App pushes start the Linux `app`
run (free now that the repo is public). Document-only pushes start nothing.

**(you)** marks steps that need you: a phone or a judgement call.

---

## A. Logic (plan 3.2 to 3.4)

- [x] **A1. `ChunkCache.load(n)`** returns a chunk once read (or throws
  for a broken one); **`PreviewChunkSource`** wraps `PreviewDocument` as an
  ST-01 `ChunkSource`.
  - **Check:** unit tests: blocks of a page and a block by id, from memory
    and from files; only the needed chunks are read; at most 4 kept.
  - *2026-12-04:* done. Callers waiting for the same chunk share one read;
    a broken chunk throws, also when asked again. A test resolves an ST-01
    scope through the source (a page with no text moves on).
- [x] **A2. `checkPages`:** the page-input check (plan 3.3).
  - **Check:** unit tests: valid start and range; empty (no message);
    0, below 1, above N; letters, decimals, signs; spaces trimmed; end before
    start; end above N; messages carry the valid range.
  - *2026-12-04:* done, in `lib/src/start_from/page_input.dart`. The
    results carry the numbers; the screen turns them into messages (C1).
    Leading zeros are fine ("042" is 42); other digits ("٤") are not.
- [x] **A3. Section facts:** end page of a section; the 5-row short list
  (the chosen section and the ones after it).
  - **Check:** unit tests: sections starting at a page top and mid-page,
    nested levels, the last section, a one-page section, no sections.
  - *2026-12-04:* done, in `section_facts.dart`, with `sectionAt` (the
    section of a page, for the page hint). Near the end, the short list is
    filled with earlier sections, so it keeps 5 rows.
- [x] **A4. Scope file:** `scope.json` read and write in the import folder;
  `start.json` removed; "Start from the beginning" deletes the file.
  - **Check:** tests: each scope kind written, passes the ST-01 scope
    schema, read back the same; a missing or broken file reads as `whole`.
  - *2026-12-04:* done, in `scope_file.dart`. A file that fails the ST-01
    schema also reads as `whole`. Writing `whole` removes the file.
    `start.json` goes in B1, with the controller that writes it.

## B. State (plan 3.5, 3.6)

- [x] **B1. `PreviewController`** keeps a `Scope` and its `ResolvedScope`
  (in place of ST-10's start position). A tapped paragraph becomes a
  `startFrom` block scope. Choosing writes `scope.json`; a failed write
  keeps it for the session.
  - **Check:** unit tests for each scope kind; ST-10 tests moved to
    `scope.json` and passing.
  - *2026-12-04:* done. `PreviewSettings` holds the scope and its
    resolved start and end; a tapped paragraph is resolved at once, without
    reading text. `start.json` and its file code are gone. The sample
    document used by the preview tests now has 5 real sections (its map
    said 5 but listed none).
- [x] **B2. Card state:** a notifier for the tab, chosen section, typed
  pages and stop option; it builds the scope and resolves it after valid
  input and a 300 ms pause (skipped pages, nothing to read).
  - **Check:** unit tests: each tab and stop option gives the right scope;
    the hint facts; "nothing to read"; typing quickly resolves once.
  - *2026-12-04:* done, in `start_from_card.dart`. Found: running headers
    sit before most section headings, so a section's end page from the map
    alone came out one page late. The end page now reads the next
    section's first page and counts only spoken text before its start
    (A3's `sectionEndPage` is now async).

## C. Strings (plan 3.7)

- [x] **C1. Strings** for the card, the full list, the messages, the scope
  line, "Ends here" and "Start from the beginning", with page-kind variants.
  - **Check:** `flutter gen-l10n`; the no-literals test passes.
  - *2026-12-04:* done: 35 entries (`startFrom...`, and `preview...` for
    the scope line, "Ends here" and "Start from the beginning").

## D. Screen (spec 4)

- [x] **D1. The card:** tabs (Section hidden with no sections, and the
  note), the short section list, the page fields with the range and hint,
  the stop option, the button and its labels.
  - **Check:** widget tests for each part, on PDF, DOCX, TXT and pasted
    maps, and a PDF with printed labels.
  - *2026-12-04:* done (`start_from_view.dart`, in the preview header
    above the switch). Found and fixed: the dark theme's error red was too
    dark to read (now a light red); the selected tab's text failed contrast
    in dark (now the main text colour on the chip background); list rows
    need the card to be its own Material. The header is taller now, so the
    preview tests use a 390 x 1400 screen to reach the text.
- [x] **D2. All sections:** the full list at `/home/preview/sections`;
  tapping a row selects it and goes back.
  - **Check:** widget tests: 899 made-up sections, indents, the chosen row
    marked, back keeps the card's state.
  - *2026-12-04:* done (`section_list_screen.dart`). It opens near the
    chosen section.
- [x] **D3. Choosing:** the scope line under the header, "Start from the
  beginning", the "Starts here" and "Ends here" markers, the jump to the
  start.
  - **Check:** widget tests: each scope kind's line and markers; the start
    block on screen after choosing, deep in a 60-page document; the reset.
  - *2026-12-04:* done. A choice from the card asks the text to jump; a
    tapped paragraph doesn't (it is already on screen). "Ends here" is a
    tag under the last block. The line uses the pages the user chose for a
    range, and the resolved pages for a section.

## E. Quality checks (spec 6)

- [x] **E1. Accessibility and large text** on the card (both tabs, with a
  message), the full list and the scope line, both themes (the ST-08 set).
  - **Check:** all pass.
  - *2026-12-04:* done (`start_from_accessibility_test.dart`). Found and
    fixed: the error colour was too dark in the dark theme; the disabled
    button now has readable colours; helper, error and message text was
    too small for the contrast check (now 14 and 15 px); the field outline
    now meets 3:1; the end field's label was the same as the checkbox's
    (now "End page"); the floating label is bold. The checks wait 2 s for
    colours to finish fading, and unfocus fields first.
- [x] **E2. Goldens:** the card on the Section tab and on the Page tab with
  a range, both themes; the preview golden updated.
  - **Check:** made by CI in F1, checked by eye.
  - *2026-12-04:* test cases written (`golden_test.dart`); the images come
    from CI in F1. The preview goldens are now 390 x 1400, so the text
    under the taller header still shows; the sheet opens from a paragraph.
    A trial run on Windows (images thrown away) looked right. CI made the
    8 images (run 47396277680); checked by eye: the card on both tabs, the
    range, the scope line and "Starts here" are right in both themes.

## F. CI and phone

- [x] **F1. (you) Push, asked first;** goldens made by a hand-started run,
  checked and committed.
  - **Check:** the `app` run is green.
  - *2026-12-05:* done. Pushed with the user's OK; the `app` run on
    `fe65837` (47397677553) is green.
- [x] **F2. (you) On the Nord by hand:** the LibreOffice guide's section
  list (opens in < 1 s, scrolls smoothly); a section only; a page range;
  a bad page; a page with no text; a document with no sections; dark
  theme, largest text; TalkBack on the card and on a preview paragraph
  (left over from ST-10).
  - **Check:** as the spec says. Screenshots sent to you.
  - *2026-12-05:* done. The user checked all of them on the Nord (release
    build of `60f7cc8`), TalkBack included: all passed.
- [x] **F3. (you) iOS build:** `app.yml` started by hand with `ios: true`,
  asked first.
  - **Check:** green.
  - *2026-12-05:* done. Run 47401246228 (commit `44cbcd0`): Android and
    iOS green.

## G. Close

- [x] **G1. README** for `app/` (the card); `CLAUDE.md` status.
  - **Check:** read through.
  - *2026-12-05:* done. `app/README.md` has a "Start from (ST-11)" section;
    the ST-10 part no longer names `start.json`. `CLAUDE.md` status updated.
- [x] **G2. Verification** against spec section 8 in `verification.md`;
  story table updated.
  - **Check:** every criterion met.
  - *2026-12-05:* done. Every criterion is met; ST-11 is Done.
