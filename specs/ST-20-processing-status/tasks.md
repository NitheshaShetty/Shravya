# ST-20 · Processing status and errors: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) |
| **Plan** | [plan.md](plan.md) |
| **Status** | Done, 2026-12-13 |

Pushes are asked first. **(you)** marks steps that need you.

## A. The import flow

- [x] **A1. States:** `ImportCancelled`; `canTryAgain` and
  `isWorthRetrying` (plan 3.1).
  - **Check:** unit tests: only "Something went wrong" and "Not enough
    space" are worth retrying.
  - **2026-12-13:** done. `import_state_test.dart`, 5 tests; all 115
    import tests pass, analyze clean. An unknown error code also counts as
    "Something went wrong" (ST-07 maps it there). `canTryAgain` also needs
    the kept copy (an id). The import screen shows Cancelled like the
    checked file, with Remove, until B2.
- [x] **A2. The controller:** `cancel` gives Cancelled; `readAgain`,
  `tryAgain`; old output cleared before reading; `_startOver` knows
  Cancelled (plan 3.2).
  - **Check:** controller tests: Cancel keeps the copy; Read again and Try
    again reach Ready; the copy gone gives "Can't open this file"; Remove
    after Cancelled deletes the folder; Cancel as reading ends leaves no
    half document.
  - **2026-12-13:** done. 8 new controller tests (41 in the file); the full
    suite passes (928, 46 goldens skipped), analyze clean. Learned: after
    Cancel the reader keeps running for a moment and then clears its
    output. A quick Read again could have lost its new output to that, so
    `read()` now waits for the old read to stop (`_reading`), then clears
    old output, then reads. The race test cancels at 11 moments; each ends
    either Ready and listed, or Cancelled and not listed.

## B. The screens

- [x] **B1. Progress:** `ReadingProgress`; used on the import screen and
  in the Library's Processing card; strings (plan 3.3, 3.6).
  - **Check:** widget tests: Preparing, the page line, text files, the
    bar, the screen reader label only at quarters; the Processing card.
  - **2026-12-13:** done. `reading_progress.dart`; `reading_progress_test.dart`,
    9 tests; the full suite passes (937, 46 goldens skipped), analyze
    clean. `readingLine` and `libraryReadingPage` are gone; the Library card
    uses the same words as the import screen ("Reading page 12 of 120"), and
    its screen reader label is now "{name}, {status}, opens the import." No
    golden showed reading before; B4 adds one.
- [x] **B2. The import screen:** Cancelled with Read again; Try again;
  Ready with Open; old strings removed (plan 3.4).
  - **Check:** widget tests for spec 4.3 and 4.4; Back on Cancelled
    removes.
  - **2026-12-13:** done. 6 new screen tests (21 in the file); the full
    suite passes (943, 46 goldens skipped), analyze clean. `readyLine`
    ("Ready: 120 pages, 8 sections.") is gone: the line is now "Your
    document is ready." with Open, which only shows when the preview did
    not open by itself (B3).
- [x] **B3. Ready while away:** the shell's SnackBars; the import screen
  goes to the preview only when on screen (plan 3.5).
  - **Check:** widget tests with the router: Ready and Failed while on the
    Library tab (no jump to Home, Open and See why work); no SnackBar on
    the import screen.
  - **2026-12-13:** done. `away_test.dart`, 7 tests; the full suite passes
    (950, 46 goldens skipped), analyze clean. The paste screen also counts
    as "in view": it goes to the import screen at once, so a short paste
    could end before the route changes. The message shows once (the tabs'
    own Scaffolds don't repeat it). Coming back to Home after being away
    shows "Your document is ready." with Open (B2).
- [x] **B4. Accessibility and golden cases.**
  - **Check:** the ST-08 set; 200% on 360 x 640, both themes. The full
    suite passes on the PC (goldens wait for Linux).
  - **2026-12-13:** done. Import screen: reading with pages, Cancelled,
    Try again and Ready after away, in both themes, with the ST-08 checks
    and 200% on 360 x 640. The away message: tap targets, labels and 200%
    (Open and See why stay reachable). Its screen contrast check misread a
    wrapped dark line as 3.84 (it reads the letters' soft edges as the
    text colour); as in ST-14, that check is left out there and the
    SnackBar's colour pairs are checked from the theme instead (14.6:1 and
    16.6:1 dark, 17:1 light). Golden cases `import_reading`,
    `import_cancelled`, `import_try_again`, light and dark (6 new). Full
    suite: 976 pass, 52 goldens skipped; analyze clean.

## C. CI and phone

- [x] **C1. (you) Push, asked first;** goldens made on Linux, checked,
  committed.
  - **Check:** the `app` run is green.
  - **2026-12-13:** done. Pushed after the user said yes. Golden run
    49098834959 made the 6 new images (no old one changed); all checked by
    eye and committed. That run also failed one ST-18 test, "opening another
    while reading stops it and saves its place": it waited for any saved
    place and could read the one Play saves first (offset 0) on a slow
    machine. It passed 5 of 5 on the PC. Fixed in the test only (wait for
    offset 33), pushed with the user's yes. CI run 49099783714: success,
    1,028 tests.
- [x] **C2. (you) On the Nord by hand:** progress on the largest corpus
  PDF; Cancel and Read again; switch to Library while reading, then Open;
  TalkBack on the progress and the message.
  - **2026-12-13:** done. Release APK (79.7 MB) installed over the old one
    (data kept); `libreoffice-7.4-getting-started.pdf` (516 pages) copied
    to the phone's Download folder. The user checked all four steps on the
    Nord, TalkBack too: "all working on the Nord".
- [x] **C3. (you) iOS build,** asked first.
  - **Check:** the build passes.
  - **2026-12-13:** done. iOS run 49101534798 on `9d2c9d7`: android and
    iOS both success. Not tried on an iPhone (none here).

## D. Close

- [x] **D1. README, `CLAUDE.md`, `verification.md`, story table.**
  - **2026-12-13:** done. All 6 criteria PASS ([verification](verification.md)).
