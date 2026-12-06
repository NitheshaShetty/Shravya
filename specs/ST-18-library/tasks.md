# ST-18 · Local library: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) (approved 2026-12-06) |
| **Plan** | [plan.md](plan.md) (approved 2026-12-06) |
| **Status** | Done, 2026-12-06 ([verification](verification.md)). |

Work top to bottom. Each task ends with a **Check** that must pass before
ticking it. Commit after each group with the message prefix `ST-18:`.

**Pushing:** ST-18 pushes are asked first. App pushes start the Linux `app`
run. Document-only pushes start nothing.

**(you)** marks steps that need you: a phone or a judgement call.

---

## A. The open document (plan 3.2, 3.3)

- [x] **A1. The open document holder:** `openDocumentProvider` (a
  Notifier holding `KeptDocument`) replaces the `keptDocumentProvider`
  override; `main` sets its first value; `readyImportIdProvider` comes
  from it; reading and the preview read the place and scope from it.
  A test helper sets the open document for tests that used
  `FixedController(ImportReady)`.
  - **Check:** the full suite passes with no change in behaviour.
  - *2026-12-06: done. `openDocumentProvider` in `kept_document.dart`
    starts from `keptDocumentProvider` (still set in `main`, now only the
    start value). Ready opens the document, and dropping it closes it.
    The preview screen reads Ready from the open document. Tests use
    `fixedImport(state)` (in `test/import/fakes.dart`), which also opens a
    Ready document; the Go to bench takes the open document as a
    parameter. One Go to test now closes the document directly. Full
    suite: 679 pass.*
- [x] **A2. Import adds, never drops a library item:** Ready writes
  `ready.json` and opens the document; the import screen's `build`
  starts Idle; `_startOver` deletes only a folder that is not Ready yet;
  "Done" and Back from the preview close the screen and keep the
  document.
  - **Check:** unit and widget tests: Ready opens it; a second import
    keeps the first folder; Cancel and a failed import leave nothing;
    Done and preview Back keep it. The changed ST-09 and ST-10 tests
    follow the new rule.
  - *2026-12-06: done. The import screen's state starts Idle; a Ready
    folder is never deleted by a new import, Remove or Back; the open
    document changes only when the new import is Ready. There is no
    "Done" button any more (ST-10 replaced it with the preview), so the
    change is the preview's Back: it now just goes back (no pop handler;
    one that changed state failed when go_router removed the route during
    a rebuild). The preview goes Home when the open document closes.
    Until B1, a restart still removes every folder but the open one.
    Full suite: 682 pass.*

## B. The library (plan 3.1, 3.4)

- [x] **B1. `item.json` and the listing at start:** `library_store.dart`:
  `item.json` (title, favourite, added, lastPlayed, pageKind, pages,
  language) written whole; `load()` lists items, gives ST-17's kept
  document an `item.json`, removes unfinished and broken folders, adds
  up sizes; Ready writes `item.json`.
  - **Check:** unit tests for each case in plan 4 row 1 (listing part).
  - *2026-12-06: done, `lib/src/library/library_store.dart` (`ItemInfo`,
    `LibraryItem`, `load()`); `main` uses `load()`, and ST-17's
    `startUp()` and `openKept()` are gone (their tests moved to `load()`).
    `item.json` also keeps the map's title, so the list needs no map for
    the title. A map that can't be read still lists, with Ready's pages
    and a page kind from the file type. 15 tests in
    `test/library/library_store_test.dart`, one more in the import tests.
    Full suite: 694 pass.*
- [x] **B2. `libraryProvider` and opening:** add, rename, favourite,
  delete, touch; changes saved before the list changes; `open(id)` (stops
  reading, saves its place, opens the item, writes `kept.json`); closing
  after deleting the open item; the place saver updates the open item's
  place and `lastPlayed`.
  - **Check:** unit tests: each action, a failed write leaves the list as
    it was; opening another while reading; delete of the open item; a
    restart opens the last one.
  - *2026-12-06: done, `lib/src/library/library.dart`. A new import goes
    through `addAndOpen`, so it also stops what was being read first.
    Opening stops reading only when playing or paused (Stop on an idle
    document would drop its place in memory). The place saver takes the
    store and the library before each write: opening another document
    disposes the saver while Stop's write is still going. "Last played"
    is set when reading starts. 15 tests in
    `test/library/library_test.dart`; the ones that read real files wait
    for them (one failed once under load before that). Full suite: 709
    pass.*
- [x] **B3. Filter, sort, search:** `library_view.dart`; the sort kept
  with `shared_preferences`; the accent table.
  - **Check:** unit tests: each filter; both sorts, never played last;
    search by part, case, accents; all together; the sort kept.
  - *2026-12-06: done, `lib/src/library/library_view.dart`. The shown
    list is `libraryShownProvider`; the import being read is its own
    value (`libraryProcessingProvider`), shown under All and Processing
    and matched by its file name, so the Processing filter lists no
    library item. Search trims spaces and also drops accent marks typed
    on their own; "ß", "æ" and "œ" fold to "ss", "ae" and "oe". Ties keep
    a fixed order (by id). The sort store opens in `main` with the
    others. 25 tests in `test/library/library_view_test.dart`. Full
    suite: 734 pass.*

## C. The Library tab (plan 3.5)

- [x] **C1. The screen:** header and sort menu, search, chips, the lazy
  list, empty library and empty filter, the storage line, the Processing
  row; tapping an item opens it in the preview.
  - **Check:** widget tests for each.
  - *2026-12-06: done, `lib/src/library/library_screen.dart` and the first
    part of `library_item_card.dart` (badge, title, "Open", star; C2 adds
    the rest). The list is a lazy sliver list: with 200 items fewer than
    20 cards are built. An empty library with an import being read shows
    the Processing row, not the empty message. "Choose a file" starts the
    import; Home's listener opens the import screen, as from Home. An
    item whose files are gone offers Delete (spec 7). The old placeholder
    string is gone, and the ST-08 tab test now checks the empty message.
    12 tests in `test/library/library_screen_test.dart`. Full suite: 746
    pass.*
- [x] **C2. The item card:** badge, title, "Open", star, place and voice
  (each state, sections or none, DOCX, TXT, a scope choice), progress
  bar, status, date added; section titles read per row and cached; one
  screen-reader item with More on its own; strings.
  - **Check:** widget tests for each case in spec 6 row 3, dates with a
    fixed clock.
  - *2026-12-06: done. The lines are worked out in
    `lib/src/library/library_lines.dart` (unit tested); each card reads
    its own map's sections and `voice.json` once, when first built
    (`libraryFactsProvider`, kept; a voice change refreshes it). A
    section choice's last page comes from the map alone (the page before
    the next section at its level), close enough for a progress bar. Two
    new colour tokens from the mockups, `done` (Completed) and
    `busyText`, with contrast checks, and checks for the badge, the
    "Open" label and the chosen chip. The More button and long press are
    ready but hidden until D adds the menu. Dates are shown in local time.
    15 unit tests in `library_lines_test.dart`, 11 widget tests in
    `library_item_card_test.dart` (200% text on 360 x 640 included).
    Full suite: 784 pass.*

## D. The item menu (plan 3.6)

- [x] **D1. Rename and the shown title:** `documentTitleProvider` used by
  the preview, the player, Home's card and the lock screen; the rename
  dialog (empty refused, 120 characters).
  - **Check:** widget tests: the new title everywhere; refused and long
    names.
  - *2026-12-06: done. `documentTitleProvider` (in `library.dart`): the
    open item's title from the library, else the map's title or file name.
    The preview, the player, Home's card and the lock screen use it; the
    lock screen updates on a rename while reading (it now listens to the
    title too). The player now falls back to the file name when the map
    has no title, as the others did. The item menu
    (`library_menu.dart`) opens from More or a long press, with Rename for
    now; D2 and D3 add the rest. The dialog starts with the title
    selected, trims spaces, refuses an empty name, and stops at 120
    characters (a longer file name starts cut to 120). 9 tests in
    `test/library/rename_test.dart`, one more in the media bridge tests.
    Full suite: 794 pass.*
- [x] **D2. Favourite and Delete:** the toggle and its snack bar; the
  delete confirmation; the open item; a delete that fails part-way.
  - **Check:** widget tests for each.
  - *2026-12-06: done, in the item menu. Favourite says "Added to
    favourites" or "Removed from favourites" (or "Couldn't save the
    change."); the menu reads the item fresh, so its words match the star.
    Found while testing: deleting the open document from the Library made
    the preview (still open on the Home tab) jump to Home. Now, when the
    Library is in front, the Home tab goes back to its first screen
    without coming to the front. A delete also forgets the card's cached
    facts. 6 tests in `test/library/favourite_delete_test.dart`
    (reading while deleting the open one, a held file). Full suite: 800
    pass.*
- [x] **D3. Resume from…:** the sheet with "Last position"; `goTo.startAt`
  for a section or a page from an idle document with a saved place.
  - **Check:** unit and widget tests: last position (open or not,
    finished, never played); a section and a page with Return offered and
    the saved place unchanged until the window closes.
  - *2026-12-06: done. `goTo.startAt(target)` in `go_to.dart`: idle with
    a saved place, that place and its scope become "where you were"
    (Return offered, the saved place kept until the window closes);
    finished or never played, it just reads there; playing or paused, it
    is a normal jump (paused then plays). The sheet is ST-16's Go to sheet
    with a title, a "Last position" row on top and its own choose action
    (`resume_from_sheet.dart`), in the app's theme. It reads the item's
    map without opening it, so closing the sheet changes nothing; a
    choice opens the item, then reads, then shows the player. Back from
    the player returns to the Library. A map that can't be read gives
    "can't be opened". 8 tests in `test/go_to/start_at_test.dart`, 10 in
    `test/library/resume_from_test.dart`. Full suite: 818 pass.*

## E. Look and accessibility

- [x] **E1. Accessibility:** the ST-08 set on the Library (items, empty,
  menu, sheet, dialogs), both app themes, 200% text on 360 x 640; colour
  pairs for any new token.
  - **Check:** all pass.
  - *2026-12-06: done, `test/library/library_accessibility_test.dart` (30
    tests): the four guidelines on the items, the Processing row, empty,
    no match, the menu, Resume from… and both dialogs, light and dark;
    200% on 360 x 640 for each, the list scrolled to the storage line, and
    the chips scrolling sideways. The new tokens' pairs were added in C2.
    The text-contrast check misreads Material's text field in the rename
    dialog (a pale grey the dialog does not draw, whatever the focus,
    selection or outline), so that one check is left out there, with the
    reason in the test; the dialog uses only checked colour pairs. The
    rename field now has ST-11's outline (3:1) and wraps to 3 lines, so a
    long name shows whole; Enter still saves (a new test). Full suite:
    849 pass.*
- [x] **E2. Goldens:** the Library with items, the empty Library, the
  Resume from… sheet; light and dark.
  - **Check:** golden cases written; images made in F1.
  - *2026-12-06: six cases in `golden_test.dart`, with a fixed clock and
    four items (open and starred, a page range, never played, finished).
    A local render (not kept: Windows) showed the sort button on its own
    line under the title; its box was stretched by `alignment`. Now the
    title and the button share one row, as in the mockup, and still wrap
    for large text. The real images come from Linux CI in F1. Full suite:
    849 pass.*

## F. CI and phone

- [x] **F1. (you) Push, asked first;** goldens made by a hand-started run,
  checked and committed.
  - **Check:** the `app` run is green.
  - *2026-12-06: pushed with your yes. The first run failed only on the six
    missing images. The goldens run made them (no other image changed);
    they were checked and committed. The next run failed once on "Enter
    saves" in the rename tests: the save had not reached the card yet on
    the slower runner. The rename tests now wait for the new title (up to
    about 2 s). Run 47669464549 is green (885 tests).*
- [ ] **F2. The 200-item start on the Nord:** a profile build with the
  library filled with 200 copies of one document (the test hook, or adb);
  time the Library's first frame.
  - **Check:** under 1 s.
  - *2026-12-06: no hook in the app: `integration_test/library_speed_test.dart`
    (run by `tool/nord_library_speed.sh`) imports one PDF (NIST SP 800-63-3),
    copies its folder 199 times, then times a start. On the Nord: reading
    200 items 468 ms, first frame 34 ms, so the start is 502 ms; the Library
    tab 43 ms; the 4 visible rows' lines 57 ms. Scrolled to the end: build
    p95 8 ms, raster p95 12 ms; 226 of 1,624 frames over 16 ms, during fast
    flings (not a spec check). Two runs before failed: one lost the app
    connection, the next did not find Home's "Choose a file" (probably files left by the first; not confirmed). The third, on a clean
    install, passed.*
- [x] **F3. (you) On the Nord by hand:** import three documents, switch
  between them and resume each where it was; Done and preview Back keep
  the document; filters, sort, search; rename (Home, player, lock
  screen); favourite; delete (the open one too); Resume from… a section;
  restart; large text; TalkBack.
  - **Check:** as the spec says.
  - *2026-12-06: done by you on the Nord with the release build: all as
    the spec says. The Pixel not checked.*
- [x] **F4. (you) iOS build:** `app.yml` started by hand with `ios: true`,
  asked first.
  - **Check:** green.
  - *2026-12-06: run 47678932309 green (iOS and Android), after the Linux
    run on the same commit. Not tried on an iPhone.*

## G. Close

- [x] **G1. README** for `app/` (the library, the open document, Done and
  preview Back keep the document); `CLAUDE.md` status.
  - **Check:** read through.
  - *2026-12-06: a "Library (ST-18)" section in `app/README.md`; the
    lines that said nothing is kept after Back, and ST-17's `startUp()`,
    now say what happens; the 200-item phone test and `lib/src/library/`
    added. `CLAUDE.md`: ST-18 Done, where the Library is, the new phone
    test.*
- [x] **G2. Verification** against spec section 8 in `verification.md`;
  story table updated.
  - **Check:** every criterion met.
  - *2026-12-06: all 5 criteria PASS ([verification.md](verification.md)).
    The story table says Done.*
