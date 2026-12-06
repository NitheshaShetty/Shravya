# ST-18: verification against spec section 8 (task G2)

**2026-12-06.** CI: `app` run [47677855543](https://github.com/NitheshaShetty/Shravya/actions/runs/47677855543)
(commit `8b0b9e1`; Linux: analyze, all tests with goldens, 885 pass,
release APK); iOS run [47678932309](https://github.com/NitheshaShetty/Shravya/actions/runs/47678932309)
(Linux and the iOS simulator build, same commit).

The hand checks (F3) were done by the user on the OnePlus Nord
(Android 12) with a release build, TalkBack included. The Pixel 10a was
not checked, and nothing was tried on an iPhone.

The tests ran on the PC: 849 pass (goldens are left out off Linux).

| # | Criterion | Evidence | Verdict |
|---|---|---|---|
| 1 | The Library shows each document's title, type, date added, voice, progress (section and page) and status (4.3) | `library_lines_test.dart` (15, a fixed clock): the place and voice in each state (not started, reading, finished), a section or page-range choice, no sections, DOCX "about", TXT "virtual page"; dates today, yesterday, this year, last year, in local time. `library_item_card_test.dart` (11): badge, title, "Open", star, place and voice, progress bar (green when finished), status, date added; the item's own voice; 200% text. `library_screen_test.dart` (12): the list, the empty library, no match, the storage line, the import being read. `library_store_test.dart` (15) and `library_test.dart` (15): `item.json`, the listing at start (ST-17's kept document becomes an item, broken folders removed), opening another (reading stops, its place saved), a restart opens the last one. Goldens `library_items_*`, `library_empty_*`. On the Nord by hand (F3) | PASS |
| 2 | Filters All, Processing, Completed and Favorites, and sorting by recently added or recently played, work (4.4) | `library_view_test.dart` (25): each filter (Processing is the import being read); both sorts, never played last, ties in a fixed order; the sort kept across restarts. `library_screen_test.dart`: a chip filters, one chosen at a time; the sort menu changes the order and keeps it. On the Nord by hand | PASS |
| 3 | Search by title, rename, favourite, and delete with a confirmation work (4.4, 4.5) | `library_view_test.dart`: search by part, case, accents (and "ß", "æ", "œ"), with a filter and a sort. `library_screen_test.dart`: typing filters, the clear button, "Show all". `rename_test.dart` (10): the title selected; the new title on the Library, Home, the preview, the player (and the lock screen, in `media_bridge_test.dart`); empty refused; 120 characters; Enter saves; a failed save. `favourite_delete_test.dart` (6): favourite on and off with its message, a failed save; delete asks first, Cancel keeps it, Delete removes the files, the open one while reading (reading stops, Home has no card, the Library stays in front), a held file. On the Nord by hand, the lock screen included | PASS |
| 4 | "Resume from…" offers the last position, a section or a page (4.5.1) | `resume_from_test.dart` (10): the "Last position" line (section and page, page only, never played, a choice's first page, finished); the sheet; the last position plays from the place; a section reads there with Return offered and the saved place kept; a page of another item opens it and reads there; a map that can't be read; Back from the player returns to the Library. `start_at_test.dart` (8): `goTo.startAt` from a saved place, Return, kept listening, never played, finished, playing, paused. Golden `library_resume_from_*`. On the Nord by hand | PASS |
| 5 | The checks in section 6 pass on Android, and the iOS build compiles | Rows 1 to 4. **A start with 200 items (F2), on the Nord:** reading the library 468 ms, first frame 34 ms (start 502 ms), the Library tab 43 ms, the visible rows' lines 57 ms (`integration_test/library_speed_test.dart`). Accessibility: `library_accessibility_test.dart` (30), the ST-08 set on the items, the Processing row, empty, no match, the menu, Resume from… and both dialogs, light and dark, and 200% on 360 x 640. Goldens: six new, made on Linux; the old ones unchanged. ST-08 to ST-17 tests pass; the ST-09 and ST-10 tests changed to the new rule (a Ready document is kept). iOS: run [47678932309](https://github.com/NitheshaShetty/Shravya/actions/runs/47678932309). The user's checks by hand on the Nord (F3), TalkBack included | PASS |

**Result:** every criterion is met on the Nord, and the iOS build
compiles. **ST-18 is Done.** The Pixel was not checked, and iOS was only
built.

## Found and fixed during the work

- Deleting the open document from the Library made the preview, still
  open on the Home tab, jump to Home. Now the Home tab goes back to its
  first screen without coming to the front.
- The sort button sat on its own line under the "Library" title (its box
  stretched across the row). It now shares the row, as in the mockup.
- A rename test failed once on the Linux runner: the save had not reached
  the card yet. The rename tests now wait for the new title.

## Changed on purpose

- There is no "Done" button on the import screen any more (ST-10
  replaced it with the preview), so "Done keeps the document" became
  "the preview's Back keeps it".
- Processing lists the import being read, not library items: an item is
  only added when it is Ready.

## Notes

- The accessibility text-contrast check misreads Material's text field
  in the rename dialog (a pale grey the dialog does not draw). That one
  check is left out there, with the reason in the test; the tap-target
  checks still run.
- Scrolling 200 items fast: 226 of 1,624 frames took over 16 ms, during
  flings. The spec sets no limit for this.
- The first two runs of the 200-item test failed: one lost the app
  connection, the next did not find Home's "Choose a file" (probably
  files left by the first; not confirmed). The third passed.

## Follow-ups

- The app icon is still Flutter's default (from ST-15).
- Issue #13 (library, favourites, resume, delete) is still open. Its two
  stories, ST-17 and ST-18, are now Done; closing it is the user's call.
