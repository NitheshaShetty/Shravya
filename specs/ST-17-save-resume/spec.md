# ST-17 · Save and resume listening position: Spec

| | |
|---|---|
| **Story** | [ST-17](../../docs/story.md#st-17--save-and-resume-listening-position) |
| **PRD** | 8.7 ("Save the last listening position", "Restore playback position after reopening the app"), 8.7.1 (position model; "closes the app while listening on page 57 … restored to within one sentence"; "the chosen start point and range must be saved … and restored on reopening"), 11 (reliability) |
| **Design** | [design/README.md](../../design/README.md): `Main` and `HomeDark` (the "Continue listening" card) |
| **Depends on** | [ST-13](../ST-13-tts-playback/spec.md) (reading, the position), [ST-16](../ST-16-go-to/spec.md) (the resume position), [ST-11](../ST-11-start-scope/spec.md) (the kept scope, `scope.json`), [ST-12](../ST-12-voice-selection/spec.md) (the document's voice) |
| **Used by** | ST-18 (the library: many documents, each with its saved place; "Resume from…") |
| **Status** | Spec approved, 2026-12-06 |
| **Next** | plan.md and tasks.md (approved) |

## 1. Why

Long documents are heard over many sittings. Today Shravya forgets
everything when the app closes: on the next start the document is gone
and the place with it. This story keeps the document and its place, so
the user can close the app, or the phone can close it, and come back to
the sentence they were hearing. Home shows where they were and starts
again with one tap.

## 2. Scope

**In:**
- **Keeping the document** across restarts: the last document that was
  read to the end of its import (ST-09 "Ready"), with its voice and
  scope. One document, as today; the library (ST-18) keeps many.
- **Saving the place:** the resume position (ST-16), saved while
  listening (4.2).
- **Resuming:** Play after a restart reads from the saved place, to
  within one sentence (4.3).
- **Home's "Continue listening" card**, as in the mockup (4.4).

**Out (later stories):**
- More than one document, and "Resume from…" with a section or a page
  (ST-18).
- Saving the place in stored audio (time offsets; Phase 3).
- Starting to read by itself when the app opens: the user presses Play.
- A changed or re-extracted document (no way to re-extract yet). The
  ST-01 rules that map an old place to a new map are used as they are
  (4.3.4).

## 3. Terms

- **Saved place:** the resume position (ST-16 4.5) written to the phone,
  with the scope being read at that moment.
- **Kept document:** the document Shravya opens again after a restart.

## 4. Requirements

### 4.1 Keeping the document

1. When a document becomes Ready (ST-09), it becomes the kept document.
   After the app closes and opens again, it is still there: the preview,
   the voice (ST-12), the "Start from" choice (ST-11) and the listening
   bar work as before the restart.
2. A new import replaces it, as today (ST-09): the old document, its
   files and its saved place are removed when the new one starts. "Done"
   on the import screen also removes it, as today.
3. Other left-over files from a closed app (an import that never became
   Ready) are still cleaned up at start (ST-09).
4. If the kept document's files are missing or cannot be read at start,
   Shravya starts as if there were none (Home with no card), and removes
   what is left. No error message: there is nothing the user can do.

### 4.2 Saving the place

1. The saved place is ST-16's resume position, so a Go to does not move it
   until the user keeps listening there.
2. **When it is saved:**
   - while playing, each time a new sentence starts (at most once every 2
     seconds);
   - on Pause, Stop and leaving the document;
   - when the app goes to the background or the screen locks;
   - when ST-16's Return window closes, or Return is used.
3. **What is saved:** the place (block, offset at the start of the
   sentence, page, section: the ST-01 position) and the scope being read
   (for example "Section only: 3. Pricing").
4. **The end:** when reading reaches the end of the scope, the place is
   saved as finished (4.3.3).
5. A save never slows reading or the screen: it is small and written in
   the background. A save that fails is tried again at the next trigger;
   no message.

### 4.3 Resuming

1. **After a restart, Play** (Home's card, the listening bar, the
   preview) reads from the saved place with the saved scope, to within one
   sentence: the sentence that was being read starts again.
2. **The player and the bar** show the saved place before Play: "Section
   3 of 5 · 3. Pricing · Page 42 of 120".
3. **Finished:** when the saved place is finished, Play starts the saved
   scope again from its start.
4. **The place no longer fits** the document (a block that is gone): the
   ST-01 rules move it to the same page, else the same section, else the
   start, and a note says so: "Your place moved to page 42." In ST-17
   this can happen only if the files changed outside Shravya.
5. **A new start point** chosen in the preview's "Start from" (ST-11)
   replaces the saved place: the user asked for it.
6. Without a restart, nothing changes: the place lives in memory as in
   ST-16, and is saved as in 4.2.

### 4.4 Home: "Continue listening"

1. When there is a kept document, Home shows the card from the mockup,
   above "Turn a document into audio", under the heading **"Continue
   listening"**:
   - the document title;
   - the saved place: **"3. Pricing · Page 42 of 120"** (no sections:
     "Page 42 of 120"; DOCX "(approx.)", TXT "Virtual page", as ST-10);
   - a **Play** button ("Resume playback" to a screen reader);
   - a progress bar: the page of the saved place out of the page count;
   - **"Voice: Aditi · English (India) · 1.25x"**.
2. **Play** reads from the saved place and opens the player, as Play does
   elsewhere (ST-14). While reading, the card's button is Pause.
3. **Tapping the card** (not the button) opens the preview.
4. **Finished:** the place line reads **"Finished"** and Play starts
   again (4.3.3).
5. Before anything was played, the card shows the start of the kept
   scope ("1. Overview · Page 1 of 12").
6. The card follows reading: its place line changes as the saved place
   does.
7. Dark in both app themes, as the mockup (a dark card on the light
   Home).

## 5. Edge cases

- **The app is killed while playing** (by the phone or swiped away): the
  last saved sentence is at most one sentence back; that is where Play
  resumes.
- **The phone restarts:** as a killed app.
- **Killed during ST-16's Return window:** the saved place is where the
  user was before the jump (ST-16 4.5).
- **Killed while starting** (before speech began): the saved place is
  the one before Play.
- **Stop, then close:** the place where Stop was pressed.
- **A document with one sentence, or a page range of one page:** saved
  and resumed the same way.
- **The kept scope was "Section only" or a page range:** resumed inside
  it, and reading stops at its end, as before the restart.
- **The saved scope no longer fits** (a section that is gone): the place
  is resumed with the whole document as the scope.
- **No space to save:** the save fails silently; the last good save
  stays (4.2.5).
- **Large text (200%) and small screens:** the card wraps; nothing is cut.

## 6. Checks and thresholds

| Measure | Threshold |
|---|---|
| Saving (unit tests): each trigger in 4.2.2; at most one save per 2 s while playing; the resume position, not the reading position, during a Return window; finished at the end; a failed save tried again | As 4.2, every case |
| Resuming (unit tests): from the saved place and scope; finished; a place that no longer fits (with the note); a scope that no longer fits; a new "Start from" replaces it | As 4.3, every case |
| Keeping the document (unit tests): Ready keeps it; a restart opens it with voice and scope; a new import and Done remove it; missing files start clean | As 4.1 |
| Home card (widget tests): the lines in each state (not played, playing, paused, finished; with and without sections; DOCX, TXT); Play; tapping the card | As 4.4 |
| Accessibility (ST-08 set), both app themes, 200% text on 360 x 640 | Pass on Home with the card |
| Goldens | Home with the card, light and dark |
| On the Nord: kill the app while playing (adb, and swiping away), reopen, Play | Resumes in the sentence that was being read, 10 times out of 10 |
| ST-08 to ST-16 tests and goldens | Still pass |

## 7. Errors

None shown. A kept document that can't be opened is dropped (4.1.4); a
failed save is tried again (4.2.5); a place that moved gets a note, not
an error (4.3.4).

## 8. Acceptance criteria

1. The place is saved on Pause, on going to the background, and while
   playing (4.2).
2. After the app is killed and opened again, Play resumes within one
   sentence of where it was (4.3).
3. Home shows "Continue listening" with the section and page (4.4).
4. The checks in section 6 pass on Android, and the iOS build compiles.

## 9. Open questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | Today the document is deleted when the app starts. What does ST-17 keep? | **The last Ready document, with its voice, scope and saved place.** Without it there is nothing to resume. One document only, as the app has now; ST-18 turns this into a library. |
| Q2 | How often to save while playing? | **At each new sentence, at most once every 2 seconds.** "Within one sentence" must hold even when the phone kills the app without warning, so a timer every 30 s is not enough. A save is a few hundred bytes, so this costs nothing noticeable. |
| Q3 | Save the place only, or the scope too? | **Both.** After a Go to outside a "Section only" scope (ST-16), reading goes to the end of the document; resuming should carry on the same way, not stop at the old section's end. |
| Q4 | Does Shravya start reading by itself when opened? | **No: the user presses Play** (the card, the bar or the preview). Speech starting on its own in a quiet room, or in a meeting, would be a bad surprise. |
| Q5 | What does Play do after the end was reached? | **Starts the saved scope again from its start,** with the card saying "Finished". The user finished; hearing the last sentence again would be odd, and starting over is what "Listen again" means. |
| Q6 | A new "Start from" choice in the preview, with a saved place? | **The new choice wins:** it replaces the saved place. The user chose it on purpose; the saved place is only a memory of the last listening. |
