# ST-18 · Local library: Plan

| | |
|---|---|
| **Spec** | [spec.md](spec.md), approved 2026-12-06 |
| **Status** | Plan approved, 2026-12-06 |
| **Next** | tasks.md, after this plan is approved |

## 1. Approach in one paragraph

ST-17 already keeps one document in its own folder, with `ready.json`,
`scope.json`, `voice.json` and `place.json`, and every screen follows one
id (`readyImportIdProvider`). ST-18 keeps **every** Ready folder instead of
one, adds a small `item.json` to each (title, favourite, dates, and a few
facts for the list), and reads the list from the folders at start. The id
the screens follow stops coming from the import screen's state and comes
from a new **open document** holder instead, so importing, opening from the
Library and deleting all just change which item is open; the preview,
reading, Go to, the voice and the place saver already start afresh when
that id changes. The Library tab is built from the mockup, with filters,
sort, search and an item menu (Resume from…, Rename, Favourite, Delete).
"Resume from…" reuses ST-16's Go to sheet with a "Last position" row on
top. Everything is tested with folders in a temporary directory and the
fake engine; the Nord check is by hand.

## 2. Library choices

No new packages. Dates use `intl` (already in, for the strings). The sort
choice uses `shared_preferences` (already in). Accents in search are
folded with a small table in Dart (Latin letters with accents to plain
letters); other scripts match as they are.

## 3. Key design

### 3.1 Folders and files (spec 4.1, 4.6)

Each library item is one folder under `imports/`, as today:

| File | What | Since |
|---|---|---|
| `manifest.json`, `chunks/` | The map and the text | ST-09 |
| `ready.json` | What Ready showed | ST-17 |
| `scope.json`, `voice.json`, `place.json` | Choice, voice, saved place | ST-11, ST-12, ST-17 |
| **`item.json`** | `title` (null until renamed), `favourite`, `added`, `lastPlayed`, and for the list: `pageKind`, `pages`, `language` | **ST-18** |

- `item.json` is written whole (temporary file, then rename), like the
  other ST-17 files.
- **`kept.json`** stays, and names the **open** document.
- **Start** (`main`): `LibraryStore.load()` lists the folders. A folder
  with `manifest.json` and `ready.json` is an item; one without `item.json`
  (ST-17's kept document) gets one, with `added` from the folder's date and
  the list facts from its manifest (read once). Folders that are not items
  (an import that never became Ready, or broken files) are deleted, as
  ST-09 did. The open item (from `kept.json`) is opened as ST-17 does; if
  it is gone, nothing is open.
- **Storage use:** the sizes of each folder's files, added up during the
  same listing.

### 3.2 The open document (spec 4.2)

- **`openDocumentProvider`** (a Notifier holding ST-17's `KeptDocument`:
  ready, scope, place) replaces the `keptDocumentProvider` override. `main`
  sets its first value.
- **`readyImportIdProvider`** then comes from it, not from the import
  screen's state. Every screen that follows the id is unchanged.
- **`open(id)`**: reads the item's `ready.json`, `scope.json` and
  `place.json`, stops reading if another document is being read (the place
  saver saves on the status change, as on Stop), sets the open document,
  and writes `kept.json`.
- **Close** (after deleting the open item): nothing open, `kept.json`
  removed. Home's card goes; the preview and the player pop back to their
  tab (as they do today when the import is dropped).
- Reading and the preview read the place and scope from the open document
  instead of the ST-17 override (the same code, one provider renamed).

### 3.3 Import (spec 4.1)

- **Ready:** writes `ready.json` and `item.json` (`added` now, the list
  facts from the manifest), adds the item to the library, and opens it.
- **The import screen's state** is only about the import in progress now.
  Its `build` starts Idle (the open document no longer lives there).
- **`_startOver`** (a new pick, Remove, Back, Cancel) deletes the folder of
  an import that is **not Ready yet** only. A Ready folder is a library
  item and is never deleted here.
- **"Done"** on the import screen and **Back from the preview** no longer
  delete anything: they close the screen. (Today both drop the document.)
  The ST-09 and ST-10 tests that check the dropping change to the new rule.
- **Processing** (spec 4.4.2): the Library shows the import screen's
  state when it is Reading, as one extra row ("Reading the document… page
  12 of 120"), under the Processing and All filters.

### 3.4 The library (spec 4.3, 4.4)

- **`LibraryItem`**: id, `ImportReady`, the `item.json` fields, the saved
  place and scope, and the folder's size.
- **`libraryProvider`** (Notifier over the list), with `add`, `rename`,
  `setFavourite`, `delete` and `touch` (last played). Each change writes
  `item.json` first and updates the list only if the write worked (spec
  7: "Couldn't save the change").
- **The place on the list** follows the open document: the place saver
  (ST-17) also updates the open item's place in the list when it writes
  `place.json`, and sets `lastPlayed` when reading starts.
- **The lines need section titles** (place and choice). Reading 200 maps
  at start would be slow (spec 5), so each row reads its own map's section
  titles when it is first built, through a small cache (`sectionTitles`
  by id). Rows off screen read nothing.
- **`libraryViewProvider`**: the filter, the sort (kept with
  `shared_preferences`, key `library_sort`) and the search text; the shown
  list is worked out from the library and these three.
- **Sort:** recently played (`lastPlayed`, newest first; never played
  after, by `added`), or recently added (`added`, newest first).
- **Search:** the shown title, folded (lower case, accents removed),
  contains the folded search text.

### 3.5 The Library tab (spec 4.3)

`lib/src/library/` replaces the placeholder:

- `library_screen.dart`: header and sort menu, search field, filter chips,
  the list (a lazy list, so 200 items are cheap), the empty states and the
  storage line.
- `library_item_card.dart`: one item, as the mockup: type badge, title
  (two lines), "Open" label, star, place and voice, progress bar, status
  line and date added. The whole card is one screen-reader item ("Q3
  Product Spec, PDF, 3. Pricing, page 42 of 120, voice Aditi, added 5
  December, favourite, open") and the More button is its own.
- The **voice** on each line: the item's own voice (`voice.json`) if set,
  else the voice ST-12 would choose for its language (from `item.json`),
  worked out with the voice list already loaded.
- Colours: the existing tokens (`card`, `border`, `textSecondary`,
  `accent`); the "processing" amber and "completed" green as in the
  mockup, as two new tokens if no existing one fits, checked for
  contrast in both themes.

### 3.6 The item menu (spec 4.5)

- **Resume from…** (`resume_from_sheet.dart`): ST-16's Go to sheet with a
  "Last position" row above its tabs.
  - Last position: opens the item if it isn't open, then does what Home's
    Play does (ST-17), and opens the player.
  - A section or page: opens the item, then **`goTo.startAt(target)`**, a
    new Go to step for an idle document with a saved place: it keeps the
    saved place (and its scope) as "where you were", starts reading at the
    target, and opens the Return window, as a jump while playing does.
- **Rename:** a dialog; the shown title comes from one place,
  **`documentTitleProvider`** (the open item's title, else the map's
  title, else the file name), used by the preview, the player, Home's card
  and the lock screen (`media_bridge.dart`).
- **Favourite:** a toggle and a snack bar.
- **Delete:** a confirmation dialog; then, if it is the open item, close it
  (3.2) and stop reading; delete the folder; remove the item. A folder that
  can't be fully deleted is tried again at the next start (it is no longer
  an item once `item.json` and `ready.json` are gone, which are deleted
  first).

### 3.7 Strings

`libraryEmpty`, `libraryEmptyButton`, `libraryNoMatch`, `libraryShowAll`,
`librarySearchHint`, `librarySearchLabel`, `librarySortPlayed`,
`librarySortAdded`, `libraryFilterAll`, `libraryFilterProcessing`,
`libraryFilterCompleted`, `libraryFilterFavorites`, `libraryOpen`,
`libraryNotStarted`, `libraryCompleted`, `libraryResumeFrom`,
`libraryReading`, `libraryAdded` (with today, yesterday), `libraryStorage`,
`libraryPlace`, `libraryScopeOnly`, `libraryMore`, `libraryCardLabel`,
the menu, sheet and dialog texts, and the errors in spec 7.

### 3.8 Folders

```
app/lib/src/library/
  library_store.dart        item.json, listing at start, sizes
  library.dart              LibraryItem, libraryProvider, the open document
  library_view.dart         filter, sort, search
  library_screen.dart       the tab
  library_item_card.dart    one item
  resume_from_sheet.dart    Resume from…
  item_dialogs.dart         rename, delete
app/test/library/           unit and widget tests
```

`resume/kept_document.dart` keeps the ST-17 files; `keptDocumentProvider`
becomes `openDocumentProvider` there.

## 4. Test and check plan, mapped to the acceptance criteria

| # | Criterion | How |
|---|---|---|
| 1 | The list shows title, type, date added, voice, progress and status | Unit: `item.json` round trip; the listing at start (items, ST-17's kept document gets `item.json`, broken and unfinished folders removed, sizes). Widget: each line in each state of spec 6 row 3; dates with a fixed clock. |
| 2 | Filters and sorts | Unit: the shown list for each filter, both sorts (never played last), search (part, case, accents), all three together; the sort kept. Widget: chips, sort menu, empty filter, "Show all". |
| 3 | Search, rename, favourite, delete with confirmation | Widget: typing filters; rename shown on the list, Home's card, the player and the media line, empty refused, 120 characters; favourite and its snack bar; delete confirm and cancel, the open item (reading stops, the card goes), a delete that fails part-way. |
| 4 | "Resume from…" offers the last position, a section or a page | Widget and unit: last position (not open, open, finished, never played); a section and a page (reading starts there, Return offered, the saved place unchanged until the window closes). |
| 5 | Section 6 on Android, iOS builds | The open document: tapping opens it; opening another while reading stops it and saves its place; a restart opens the last one. Import: Ready adds and opens; Done and preview Back keep it; Cancel and failures leave nothing. A start with 200 items on the Nord under 1 s (a debug-free profile build, timed from the log). Accessibility (ST-08 set) on the Library: items, empty, menu, sheet, dialogs; both themes; 200% on 360 x 640. Goldens: Library with items, empty Library, Resume from… sheet; light and dark. ST-08 to ST-17 tests and goldens. The Nord by hand, TalkBack. iOS build in CI. |

**The 200-item check:** a small test hook (profile builds only, off by
default) fills the library with copies of one document's folder; the
script times the first frame of the Library tab from the log. Done in the
phone task; if the hook is more trouble than it is worth, the check is
done by importing the copies with adb.

## 5. CI

Nothing new. Goldens are made by the hand-started `app` run, as before.

## 6. Dependencies

None new.

## 7. Risks

| Risk | What we do |
|---|---|
| **The open document moves out of the import screen's state**, which many screens and tests use | Every screen already follows `readyImportIdProvider`; only that provider and the two ST-17 readers change. Tests that build Ready with `FixedController` get a small helper that sets the open document instead. Done first (task group A), with the full suite run before anything else. |
| "Done" and preview Back stop deleting: someone relying on it to free space | Delete in the Library does it, with the storage line showing the space. The ST-09 and ST-10 notes are updated. |
| Reading many maps for section titles makes the list slow | Only visible rows read, once, cached; the 200-item check on the Nord. |
| A folder half deleted (a kill mid-delete) | `item.json` and `ready.json` go first, so it is not an item any more; the rest goes at the next start. |
| Two copies of the open document's place (list and `place.json`) disagree | The list's copy is updated only from the place saver's writes; the file is the truth at start. |
