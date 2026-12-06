# ST-16 · Go to page or section during playback: Plan

| | |
|---|---|
| **Spec** | [spec.md](spec.md), approved 2026-12-06 |
| **Status** | Plan approved, 2026-12-06 |
| **Next** | tasks.md (drafted) |

## 1. Approach in one paragraph

A jump is one more way to move reading, built like ST-14's moves: work out
a target position, then call ST-13's `startFrom` (playing) or `moveTo`
(paused). Two new pieces sit around that. A **Go to controller** remembers
"where you were" (the place, and the scope being read) at the first jump,
counts listening time at the new place, offers Return, and closes the
window after 30 seconds of playing. A derived **resume position** is "where
you were" while the window is open, and the reading position otherwise:
that is what ST-17 will save. The screen side is a filled **Go to** button
beside the speed, a **sheet** reusing ST-11's section row, page field and
page checks, and the **banner** from the mockup under the player's header.
All the rules are tested in a provider container with the fake engine, as
ST-14 and ST-15 are.

## 2. Library choices

No new packages.

## 3. Key design

### 3.1 Targets (spec 4.2, 4.3)

`lib/src/go_to/go_to.dart`:

```dart
sealed class GoToTarget {}
final class SectionGoTo extends GoToTarget { final String sectionId; }
final class PageGoTo extends GoToTarget { final int page; }
```

- **Section:** the first stop at or after the section's start block
  (ST-14's `TextWalker.firstStopFrom`), as the section buttons do.
- **Page:** the page's first block, whatever its role. ST-13's feed starts
  there, passes what is not spoken, and passes pages with nothing to speak
  with its usual note ("Page 2 has no text. Skipped."), so spec 4.2.5 needs
  no new code.
- **The same sentence** (spec 5): if the target's stop is the stop of the
  sentence being read, nothing happens.

### 3.2 The scope (spec 4.3.3, Q2)

- The scope being read gives `ScopeEdges` (ST-14). If the edges hold the
  target, the scope stays.
- If not, reading switches to ST-11's "start from" scope for the target
  (`StartFromScope(SectionTarget)` or `StartFromScope(PageTarget)`),
  resolved with `resolveScope`: it reads to the end of the document.
- New on `ReadingController`: `useScope(Scope, ResolvedScope)`, which sets
  the scope being read without speaking, and a public `sentencePosition`
  (the start of the sentence being read; today private).
- The scope kept in the preview (ST-11's card) does not change: Go to is
  for this listening only.

### 3.3 The Go to controller (spec 4.4, 4.5)

`goToProvider` (`Notifier<GoToState>`):

```dart
class GoToState {
  final Position? from;          // where you were; null: no window
  final Scope? fromScope;        // the scope to bring back
  final ResolvedScope? fromResolved;
}
```

- `go(target)`: if there is a place (reading is not idle), keeps
  `from ??= reading.sentencePosition` and the scope, then jumps (3.1, 3.2).
  A second jump keeps the first `from` (Q5) and starts the time again.
  Before anything was played: jump, no window (spec 5).
- **Listening time:** a `Stopwatch` runs while reading is playing and stops
  otherwise (it listens to `readingProvider`). A timer fires when the time
  left is used up; then the window closes. The window length is
  `returnWindowProvider` (30 s), so tests use a short one.
- `returnTo()`: `useScope(fromScope, fromResolved)`, then `startFrom(from)`
  if playing or `moveTo(from)` if not; closes the window.
- **Closes** when reading goes idle (Stop, leaving) or finished, and when a
  new document opens. Our own jumps pass through "starting" and "paused",
  which do not close it.
- ST-14's moves during a window: nothing to do; the window goes on.

`resumePositionProvider`: `goTo.from ?? reading.position`. A plain derived
provider; ST-17 will save it.

### 3.4 The screen (spec 4.1, 4.2, 4.4)

- **Go to button:** in `_Options` (player), the speed menu and a filled
  button (player accent, list icon, "Go to") side by side, as the mockup's
  row without Sleep.
- **The sheet** (`lib/src/go_to/go_to_sheet.dart`): a modal bottom sheet in
  the player theme, titled "Go to", with ST-11's two tabs:
  - Section: ST-11's `SectionRow` in a list that opens scrolled to the
    section being read; that row is marked "Now" (a new optional label on
    `SectionRow`). Tapping goes and closes the sheet.
  - Page: ST-11's page field (made public: `PageField`), the range
    (`pageRange`), the hint (`hintPage` and the section), the check
    (`checkPages` with no end page) and its message; the button "Go to page
    42" and the keyboard's Done.
  - No sections: Page tab only, with ST-11's line.
- **The banner** (`_Jumped`, in the player under the header): "Jumped from
  page 57" and a filled amber button "Return to where you were", colours
  from the mockup (`#2E2C4A` panel, amber button with dark text). A live
  region, so a screen reader hears it once when it appears.

### 3.5 Strings

`goToButton` ("Go to"), `goToTitle` ("Go to"), `goToPageLabel` ("Go to
page"), `goToPageButton` ("Go to page {page}"), `goToNow` ("Now"),
`goToJumpedFrom` ("Jumped from page {page}"), `goToReturn` ("Return to where
you were"). The tab names, the range, the hint and the page message are
ST-11's.

### 3.6 Look

New tokens in `PlayerColors`: `banner` (`#2E2C4A`) and `bannerText`
(`#E4E2F2`); the button uses `amber` with `background` text. Contrast is
checked as colour pairs from the tokens, as in ST-14.

### 3.7 Folders

```
app/lib/src/go_to/
  go_to.dart          targets, the controller, the resume position
  go_to_sheet.dart    the sheet
app/test/go_to/       unit and widget tests
```

## 4. Test and check plan, mapped to the acceptance criteria

| # | Criterion | How |
|---|---|---|
| 1 | Go to opens the section list and a page field, checked as in ST-11 | Widget: the button opens the sheet; both tabs; no sections; the current section marked and in view; the page checks, message and button; Done; closing changes nothing. Accessibility on the sheet (both tabs, both app themes, 200% text). Goldens: the sheet, both tabs. |
| 2 | A jump moves reading, playing or paused | Unit: section and page targets, playing (starts there), paused, not started, finished; a page with no text (the note); the same sentence (nothing); inside and outside each ST-11 scope kind (the scope stays or becomes "start from"). |
| 3 | Return for 30 seconds of listening | Unit (short window): the window closes after its playing time; paused time does not count; a second jump keeps the first place and restarts the time; moves keep it; Stop, finished and a new document close it; Return while playing and paused, with the scope back. Widget: the banner after a jump, Return, the banner going; live region. Golden: the player with the banner. |
| 4 | The resume position | Unit: follows reading with no window; stays at where you were during it; moves after the time; Return; Stop during a window keeps where you were. |
| 5 | Section 6 on Android, iOS builds | ST-08 to ST-15 tests and goldens; by hand on the Nord (a section and a page, playing and paused, Return, the 30 s, TalkBack); the iOS build in CI. |

## 5. CI

Nothing new. Goldens are made by the hand-started `app` run, as before.

## 6. Dependencies

None new.

## 7. Risks

| Risk | What we do |
|---|---|
| Starting the feed on a page's first block (a header, say) might not behave as starting on a spoken block | A unit test starts on a page whose first block is a header and on a page with no text, before the controller is built on it. |
| Two places own "the scope being read" (reading, and Go to's saved one) | Only `useScope` changes it; tests check the scope after jump, Return, Stop. |
| The bottom row gets tight with large text | The 200% check on 360 x 640; the row wraps to two lines if needed. |
