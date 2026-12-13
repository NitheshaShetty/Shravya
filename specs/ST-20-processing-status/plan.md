# ST-20 · Processing status and errors: Plan

| | |
|---|---|
| **Spec** | [spec.md](spec.md), approved 2026-12-13 |
| **Status** | Draft, 2026-12-13 |
| **Next** | tasks.md, after this plan is approved |

## 1. Approach in one paragraph

All of this lives in the import flow that ST-09 built. `ImportController`
already has the states (Checked, Reading, Ready, Problem), the page
progress and Cancel. This story adds one state, **Cancelled**, and two
actions, **Read again** and **Try again**, which both read the copy that is
already kept. A new shared widget, **ReadingProgress**, draws the page line
and bar on the import screen and on the Library's Processing card. The
"ready while away" message is a listener in the app shell. It uses the
import screen's place in the router to tell whether the person is looking
at it. No new packages, nothing saved to disk.

## 2. Packages

None new.

## 3. Key design

### 3.1 States (`lib/src/import/import_state.dart`)

The spec's statuses map to the states like this:

| Spec status | State |
|---|---|
| Added | `ImportChecked` with no problem (as now) |
| Reading | `ImportReading` (as now) |
| Ready | `ImportReady` (as now) |
| Failed | `ImportProblem`, or `ImportChecked` with a problem (as now) |
| Cancelled | `ImportCancelled(info)`, **new** |

- `ImportProblem` gets a getter, `canTryAgain`: true when the message key is
  `error.extract.internal` or `import.noSpace` (spec 4.4.1). The rule is one
  small function, `isWorthRetrying(ImportMessage)`, so it is tested on its
  own.
- "Not enough space" while copying (before reading) happens before there is
  a copy. It stays `ImportChecked` with a problem and "Choose another file",
  which picks the same file again. Only reading gets Try again.

### 3.2 The controller (`import_controller.dart`)

- `cancel()`: as now (stops, new run number), but the state becomes
  `ImportCancelled(info)`, not `ImportChecked(info)`. The partial output is
  cleared (`folder.clearOutput()`); the copy stays.
- `readAgain()`: from `ImportCancelled`. Sets `ImportChecked(info)` and
  calls `read()`.
- `tryAgain()`: from `ImportProblem` with `canTryAgain`.
  1. If the copy is gone (`folder.source(...)` does not exist): delete the
     folder, and set `ImportChecked(info without id, cantOpen)`. The screen
     then shows "Can't open this file" with Choose another file (spec
     4.4.3).
  2. Otherwise clear the output, set `ImportChecked(info)` and call
     `read()`.
- `read()` itself is unchanged apart from clearing old output first, so a
  second read never mixes with the first.
- `_startOver()` also knows `ImportCancelled`, so Remove and a new pick
  delete its copy.
- Race (spec 5, Cancel as reading ends): the run number already makes the
  later one lose. A test proves the Ready document is either kept whole or
  not at all.

### 3.3 Progress (`lib/src/import/reading_progress.dart`, new)

- `ReadingProgress(ImportReading)`: one line and a bar.
  - Before the first page (`pageCount == 0`): "Preparing document..." and a
    moving bar.
  - PDF and Word: "Reading page 12 of 120", bar `page / pageCount`.
  - Text files and pasted text (`type == DocType.txt`): "Reading...". The
    bar still uses `page / pageCount`, since the TXT reader's total is an
    estimate from the bytes read (ST-04), good enough for a bar but not for
    a page count.
- Screen reader (spec 4.2.4): the line and bar are excluded from semantics.
  A `Semantics(liveRegion: true)` label above them changes only at each
  quarter: "Reading", then "Reading, 25 percent", 50, 75. So TalkBack
  speaks at most five times.
- Used by the import screen (in place of the spinner line) and by
  `ProcessingCard` (in place of its own line and bar). The card keeps its
  layout: name, then the bar, then the line.

### 3.4 The import screen (`import_screen.dart`)

- `ImportReading`: `ReadingProgress`, then Cancel (as now).
- `ImportCancelled`: the status "Reading cancelled.", then **Read again**
  (filled) and **Remove** (outlined). Back removes, as for the other
  states.
- `ImportProblem` with `canTryAgain`: the message, then **Try again**
  (filled), **Choose another file** (outlined) and **Remove**.
- `ImportReady`: the line becomes "Your document is ready." and gets an
  **Open** button. It is normally seen for one frame only (the preview
  opens). It stays when the person was away (3.5), so coming back to Home
  shows it with Open.

### 3.5 Ready while away (`lib/src/shell/app_shell.dart`)

- "Away" means the import route is not the current location. A small
  function, `onImportScreen(String location)`, checks
  `location == Routes.import`. The location comes from the router
  (`GoRouter.of(context).state.uri.path` at the moment of the change).
- The import screen keeps its listener, but goes to the preview on Ready
  only when it is on screen. Today it calls `context.go(Routes.preview)`
  even when the person is on another tab, which pulls them back to Home.
  This story stops that.
- The shell listens to `importControllerProvider`. On a change from
  `ImportReading` to:
  - `ImportReady`, when away: a SnackBar "Your document is ready." with
    **Open** (goes to `Routes.preview`), 6 seconds.
  - `ImportProblem`, when away: "Couldn't read {name}." with **See why**
    (goes to `Routes.import`), 6 seconds.
- SnackBars are read by TalkBack by default. The action buttons are 48 dp
  as in ST-08.

### 3.6 Strings (`lib/l10n/app_en.arb`)

New: `importPreparing`, `importReadingPage` ("Reading page {page} of
{count}"), `importReadingText` ("Reading..."), `importReadingPercent`
("Reading, {percent} percent"), `importReady` ("Your document is ready."),
`importCancelled`, `importReadAgain`, `importTryAgain`, `importOpen`
("Open"), `importFailedAway` ("Couldn't read {name}."), `importSeeWhy`.

Removed when nothing uses them: `readingLine`, `readyLine`,
`libraryReading`, `libraryReadingPage`. `libraryReadingLabel` stays, fed
the new line.

## 4. Files touched

| File | Change |
|---|---|
| `lib/src/import/import_state.dart` | `ImportCancelled`; `canTryAgain`; `isWorthRetrying` |
| `lib/src/import/import_controller.dart` | `cancel`, `readAgain`, `tryAgain`; clear before reading |
| `lib/src/import/reading_progress.dart` | New: the line and bar (3.3) |
| `lib/src/import/import_screen.dart` | Cancelled, Try again, Ready with Open; preview only when on screen |
| `lib/src/library/library_item_card.dart` | `ProcessingCard` uses `ReadingProgress` |
| `lib/src/shell/app_shell.dart` | The away messages (3.5) |
| `lib/l10n/app_en.arb` and the generated files | Strings (3.6) |
| `test/import/*`, `test/library/*`, `test/shell` tests | New and updated tests (5) |
| `test/goldens` | New goldens; the import screen's reading golden changes |

## 5. Tests

| Test | What it checks |
|---|---|
| `import_controller_test.dart` (unit) | Cancel gives Cancelled and keeps the copy; Read again reads it to Ready; `canTryAgain` for internal and no space only; Try again reads the copy to Ready; the copy gone gives "Can't open this file"; Remove after Cancelled deletes the folder; Cancel as reading ends leaves no half document |
| `reading_progress_test.dart` (widget) | Preparing; page line; text files; the bar's value; the screen reader label changes only at quarters |
| `import_screens_test.dart` (widget) | Each new state's words and buttons; Back on Cancelled removes; Ready with Open |
| `library_item_card_test.dart` | The Processing card's new line and bar |
| Away test (widget, with the router) | Start reading, switch to Library, finish: the SnackBar and Open go to the preview, and the tab is not switched before Open; the same for a failure and See why; on the import screen, no SnackBar |
| Accessibility tests (ST-08 set) | Import screen in Reading, Cancelled and Try again; 48 dp; 200% text on 360 x 640, both themes |
| Goldens (Linux CI) | `import_reading` (page line and bar), `import_cancelled`, `import_try_again`, light and dark |
| On the Nord, by hand | Progress on the largest corpus PDF; Cancel and Read again; switch to Library while reading, then Open; TalkBack on the progress and the SnackBar |

"Not enough space" while reading can't be made on the phone safely. It is
covered by the controller tests with a fake store.

## 6. Risks

| Risk | What we do |
|---|---|
| Reading ends so fast that the page line never shows | Fine: the preview opens, as now (spec 5) |
| The router's location is read at the wrong moment, and the SnackBar shows on the import screen | Read it inside the listener, when the state changes; a widget test covers both cases |
| Stopping the import screen's jump to the preview changes ST-09 and ST-10 tests | Those tests run on the import screen, so they still pass; any that relied on the jump from another tab are updated |
| TalkBack speaks too often | The quarter rule (3.3), checked by hand on the Nord |
| Goldens of the import screen move | Update them on Linux CI, as before |
