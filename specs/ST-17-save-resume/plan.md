# ST-17 · Save and resume listening position: Plan

| | |
|---|---|
| **Spec** | [spec.md](spec.md), approved 2026-12-06 |
| **Status** | Plan approved, 2026-12-06 (with the Stop change in 3.3) |
| **Next** | tasks.md (drafted) |

## 1. Approach in one paragraph

Three small files in the import folder carry a document across a restart:
`ready.json` (what ST-09's "Ready" showed), the existing `scope.json` and
`voice.json`, and a new `place.json` (the saved place and the scope being
read). A pointer file names the kept document. `main` reads them before the
first frame, as it reads the theme, keeps that folder when it cleans up,
and hands them to the import and preview controllers, so the app opens on
the same document. A **place saver** watches ST-16's resume position and
reading's status and writes `place.json` on each trigger in spec 4.2. After
a restart, reading starts **idle, with a place**: the bar, player and
Home's card show it, and Play reads from it with its scope. Home gets the
dark "Continue listening" card from the mockup. Everything is tested with
in-memory folders and the fake engine; the kill-and-reopen check runs on
the Nord.

## 2. Library choices

No new packages. Files are written with `dart:io` (write to a temporary
file, then rename, so a kill mid-write never leaves half a file).

## 3. Key design

### 3.1 Keeping the document (spec 4.1)

- **`<imports>/kept.json`**: `{"id": "<documentId>"}`. Written when an
  import becomes Ready; removed when it is dropped (a new import, Done).
- **`<folder>/ready.json`**: the ImportReady fields: name, size, type,
  pasted, pages, sections, spoken words, and ST-07's note (the verdict's
  picture-only pages, so the preview's line comes back).
- **Start** (`main`): read `kept.json`; if its folder has `ready.json` and
  `manifest.json`, `cleanUp(keep: id)` and pass a `KeptDocument` (the
  ImportReady, the kept scope, the saved place) through a provider
  override. Otherwise `cleanUp()` as today and remove `kept.json`
  (spec 4.1.4).
- **`ImportController.build`** returns the kept ImportReady instead of
  Idle. **`PreviewController.build`** starts with the kept scope, resolved
  once the document is open (as ST-11's choice).
- New code in `lib/src/resume/kept_document.dart` (reading and writing
  these files) and small changes in `import_controller.dart`,
  `preview_controller.dart` and `main.dart`.

### 3.2 The saved place (spec 4.2)

`<folder>/place.json`:

```json
{ "schemaVersion": "1.0",
  "position": { ...ST-01 position... },
  "scope": { ...ST-01 scope... },
  "finished": false }
```

`PlaceSaver` (`lib/src/resume/place_saver.dart`), a provider that is
always on while a document is kept:

- **What:** `goTo.from ?? goTo.kept ?? reading.sentencePosition`: ST-16's
  resume position, at the start of the sentence (spec 4.2.1, 4.2.3), and
  the scope being read (`reading.state.scope`).
- **While playing:** listens to reading's position. When the sentence
  start differs from the last one written, it writes, at most once every
  2 s (a late change waits for the 2 s, then writes the newest).
- **At once:** on paused, idle (Stop), finished (`finished: true`) and
  failed; when ST-16's window closes or Return is used; when the app
  hides (`AppLifecycleListener.onHide`), and on `onDetach`.
- **Writes in the background**, one at a time; a newer place replaces a
  waiting one. A failure is ignored; the next trigger writes again.
- **Tests** inject a fake clock for the 2 s and an in-memory store.

### 3.3 Idle with a place (spec 4.3)

ST-13's idle has no position. ST-17 lets idle keep one:

- **After a restart:** reading starts `idle` with the saved position and
  scope (`ReadingController.build` takes them from `KeptDocument`), and a
  `finished` flag.
- **Play from idle with a place:** resolves the saved scope (falling back
  to the whole document if it no longer fits, spec 5), restores the place
  with ST-01's `restorePosition` (steps 2 to 4 give the note "Your place
  moved to page N", spec 4.3.4), then `startFrom` it: it starts at the
  sentence's start. Finished: starts the scope from its start (Q5).
- **Stop keeps the place:** today Stop forgets it, and the next Play
  starts the scope again (ST-13). The approved spec says "Stop, then
  close: the place where Stop was pressed". So that Play does the same
  with or without a restart, **Stop becomes "idle with a place"**: the
  next Play goes on from where Stop was pressed. The listening bar and
  the media controls treat idle as today (no lock-screen controls).
  *This changes ST-13's Stop rule (confirmed with the plan).*
- **A new "Start from" choice** (ST-11) clears the place (Q6): reading
  goes idle with no place, and `place.json` is removed.
- The player's lines, the bar's "where" line and Home's card read the
  place from reading's state, so they show it before Play (spec 4.3.2).

### 3.4 Home: "Continue listening" (spec 4.4)

`lib/src/home/continue_card.dart`, above the existing card when a document
is kept:

- The heading "Continue listening" (the section-heading style from the
  mockup), then a dark card: `PlayerColors.background` panel, the file
  icon on `raised`, the title, the place line in `textSoft`, the round
  white Play button, a 4 px bar (`line` track, `amber` fill: page / pages),
  and "Voice: Aditi · English (India) · 1.25x".
- **The place line:** reading's position (or the scope's start before any
  Play): `"3. Pricing · Page 42 of 120"`, ST-10's page words for DOCX and
  TXT; "Finished" when finished.
- **Play:** as the listening bar's Play: starts reading and opens the
  player; Pause while reading.
- **Tapping the card:** opens the preview.
- One screen-reader item for the card ("Q3 Product Spec, 3. Pricing, page
  42 of 120, voice Aditi"), and the Play button on its own ("Resume
  playback").

### 3.5 Strings

`continueTitle` ("Continue listening"), `continuePlace` ("{section} ·
{page}"), `continueFinished` ("Finished"), `continueVoice` ("Voice: {voice}
· {language} · {speed}"), `continueResume` ("Resume playback"),
`continuePause` ("Pause playback"), `continueCardLabel` (the card's
screen-reader text), `resumePlaceMoved` ("Your place moved to page
{page}."). Page words are ST-10's.

### 3.6 Look

No new tokens: the card uses the player's colours, as the mockup does.
Contrast is checked as colour pairs, as in ST-14 and ST-16.

### 3.7 Folders

```
app/lib/src/resume/
  kept_document.dart   kept.json, ready.json, place.json; KeptDocument
  place_saver.dart     when and what to save
app/lib/src/home/
  continue_card.dart   the "Continue listening" card
app/test/resume/       unit tests
app/integration_test/resume_test.dart, app/tool/nord_resume_test.sh
```

## 4. Test and check plan, mapped to the acceptance criteria

| # | Criterion | How |
|---|---|---|
| 1 | Saved on Pause, background and while playing | Unit (fake clock, memory store): each trigger in spec 4.2.2; one write per 2 s while playing, the newest place; the resume position during a Return window; `finished` at the end; a failed write tried at the next trigger; files written whole (temporary file, then rename). |
| 2 | After a kill, resumes within one sentence | Unit: `KeptDocument` round trip; start with a kept document (Ready, scope, voice, place); missing or bad files start clean; a new import and Done remove it. Reading: idle with a place; Play resumes from the sentence's start with the saved scope; finished; a place that moved (the note); a scope that no longer fits; Stop keeps the place; "Start from" clears it. **Nord:** `tool/nord_resume_test.sh` kills the app while playing (`am force-stop`, and `am kill` after Home), opens it again and presses Play, 10 times; each resume must be in the sentence that was being read. |
| 3 | Home shows "Continue listening" | Widget: the card's lines in each state (not played, playing, paused, finished; sections or none; PDF, DOCX, TXT); Play opens the player; Pause; tapping opens the preview; no card with no document. Accessibility on Home with the card, both themes, 200% on 360 x 640. Goldens: Home with the card, light and dark. |
| 4 | Section 6 on Android, iOS builds | ST-08 to ST-16 tests and goldens; the Nord by hand (TalkBack on the card); the iOS build in CI. |

**The Nord script:** a profile build. Part A (`flutter drive
--keep-app-running`) opens the sample document, plays, and prints the
sentence being read just before the kill. The script kills the app, then
part B starts it with the same APK without reinstalling
(`--use-application-binary`) and prints where Play resumes. If `flutter
drive` cannot start without reinstalling (which would wipe the data), the
check is done by hand with the app printing each save and each resume to
the log in profile builds. This is found out in the first phone task.

## 5. CI

Nothing new. Goldens are made by the hand-started `app` run, as before.

## 6. Dependencies

None new.

## 7. Risks

| Risk | What we do |
|---|---|
| **Stop changes meaning** (ST-13: Stop then Play starts the scope again; now it goes on from where Stop was) | Spec 5 asks for it after a restart; doing the same without a restart keeps Play predictable. The ST-13 tests that check Stop then Play are changed to the new rule. Confirmed with the plan (2026-12-06). |
| A kill during a write leaves a broken `place.json` | Write to `place.json.tmp`, then rename (atomic on Android and iOS). A bad file is read as "no place" (start of the scope). |
| Saving too often wears the phone or costs battery | At most one small write per 2 s, only while playing and only when the sentence changed. |
| The phone kills the app without `onHide` (low memory) | The per-sentence saves cover it: at most one sentence (or 2 s) is lost. |
| `flutter drive` reinstalls and wipes the data between parts | Found out in the first phone task; the by-hand fallback is in 4. |
