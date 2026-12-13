# ST-20 · Processing status and errors: Spec

| | |
|---|---|
| **Story** | [ST-20](../../docs/story.md#st-20--processing-status-and-errors) |
| **PRD** | 8.6 (Processing statuses, Progress display), 9.6 (Processing screen) |
| **Design** | No mockup. It uses the import screen (ST-09) and the Library's Processing card (ST-18). |
| **Depends on** | [ST-09](../ST-09-document-import/spec.md) (import and reading, Cancel), [ST-18](../ST-18-library/spec.md) (the Library, the Processing filter) |
| **Status** | Done, 2026-12-13 ([verification](verification.md)) |
| **Next** | – |

## 1. Why

Reading is fast: the Nord reads 120 pages in about 1 second (ST-02), so
the largest files (2,000 pages) take some seconds. Even so, the import
screen says only "Reading your document..." with a spinner, and the person
can't tell how far it has got.

When reading fails for a reason that may not happen again ("Something went
wrong... Please try again"), there is no Try again button. The only way is
to pick the file again.

After Cancel, the screen goes back to Continue with no word that reading
was stopped. And when the person switches to another tab while a document
is read, nothing tells them when it is ready.

## 2. Scope

**In:**
- Clear statuses for a document while it is brought in (4.1).
- Progress while reading: "Reading page 12 of 120" and a bar (4.2).
- Cancel, and a clear "Cancelled" state with Read again (4.3).
- Try again after a failure that may not repeat, using the copy already on
  the phone, so the file is not picked again (4.4).
- "Your document is ready" when reading ends while the person is on
  another tab (4.5).

**Out:**
- The audio statuses "Generating audio" and "Processing audio", and "Your
  audio is ready". Shravya reads aloud with the phone's speech engine, so
  no audio file is made. They come with generated audio (Phase 3), and
  this design leaves room for them (Q1).
- The time left. Reading takes seconds, so it would almost never show
  (Q2).
- Keeping an import that the phone cut short (Shravya closed while
  reading). It is lost, as today (Q3).
- Reading while Shravya is closed (a background service). Q3.
- Several imports at once. Still one at a time (ST-09 Q5).
- Try again for failures that would fail the same way (locked, damaged,
  scanned, too large). They keep "Choose another file".

## 3. Terms

- **Import:** a document from the moment it is picked or pasted until it is
  Ready, Failed or removed.
- **Reading:** taking the text out of the file (ST-02 to ST-07). The PRD
  calls it "Extracting text".
- **The copy:** the private copy of the file Shravya keeps (ST-09 4.7).

## 4. Requirements

### 4.1 Statuses

Each import has one status. The words are the ones the person sees.

| Status | PRD name | Shown as | Where |
|---|---|---|---|
| Added | Uploaded | "The file looks fine. Tap Continue to read it." (as now) | Import screen |
| Reading | Extracting text | "Reading page 12 of 120" | Import screen, Library (Processing) |
| Ready | Ready / Completed | "Your document is ready." | The preview opens (as now), or the message in 4.5 |
| Failed | Failed | The ST-07 message | Import screen |
| Cancelled | Cancelled | "Reading cancelled." | Import screen |

1. "Completed" in the Library already means "listened to the end" (ST-18).
   It is not used for imports, to avoid two meanings.
2. Statuses are not saved. An import that is Ready is a Library item, as
   today; one that is not Ready is removed at the next start, as today.

### 4.2 Progress while reading

1. The import screen shows **"Reading page 12 of 120"** and a bar that
   fills as pages are read. Before the page count is known, it shows
   "Preparing document..." and a moving bar.
2. A pasted text or a text file shows "Reading..." with the bar, since its
   pages are made while it is read (ST-04).
3. The Library's Processing card shows the same words and bar (it already
   shows the page line).
4. To a screen reader, the status is read when it starts and then every
   25% (not every page): "Reading, 25 percent".

### 4.3 Cancel

1. **Cancel** stays on the import screen while reading, as now. Back does
   the same.
2. After Cancel, the screen shows **"Reading cancelled."** with **Read
   again** and **Remove**. Read again reads the copy from the start; Remove
   deletes it (ST-09 4.7).
3. Cancel stops within 1 second, as ST-09 measured.
4. Nothing is added to the Library.

### 4.4 Try again

1. A failure is **one to try again** when trying again might work:
   - "Something went wrong" (an internal error);
   - "Not enough space" (the person may free some up).
2. For those, the screen shows the message with **Try again** first, then
   **Choose another file** and **Remove**.
3. Try again reads the copy again, from the start, with no new pick. If the
   copy is gone (deleted by the system), it shows "Can't open this file"
   with Choose another file.
4. Other failures (locked, damaged, scanned, empty, too large, not a
   supported file) show what they show now, with no Try again.
5. Try again can be used as often as needed. The "Something went wrong"
   message already says "If it keeps happening, report it." (ST-07).

### 4.5 Ready while on another tab

1. If reading ends with Ready while the person is not on the import
   screen, a short message shows at the bottom: **"Your document is
   ready."** with **Open**. Open goes to the preview (ST-10).
2. If reading ends with Failed while the person is away, the message is
   **"Couldn't read [name]."** with **See why**, which opens the import
   screen.
3. The message stays 6 seconds, and a screen reader reads it.
4. On the import screen itself nothing changes: Ready opens the preview, as
   now (ST-10 Q5).

## 5. Edge cases

- **Reading is very fast** (under a second): "Your document is ready."
  is not shown on the import screen; the preview opens, as now.
- **The phone locks while reading:** reading goes on while Shravya is in
  the background (ST-09 4.5); the progress is right when the screen comes
  back. If the phone closes Shravya, the import is lost, as today (Q3).
- **Cancel just as reading ends:** whichever comes first wins; no
  half-saved document.
- **Space runs out while reading:** "Not enough space" with Try again
  (4.4).
- **Large text (200%) on a small screen:** the status line and buttons wrap
  and are not cut off.

## 6. Checks and thresholds

| Measure | Threshold |
|---|---|
| Statuses (controller tests): Added, Reading, Ready, Failed, Cancelled, in every path | As 4.1 |
| Progress (widget tests): page line, bar, "Preparing document...", text files | As 4.2 |
| Cancel (widget tests): "Reading cancelled.", Read again, Remove | As 4.3 |
| Try again (controller tests): which failures offer it; the copy read again; the copy gone | As 4.4 |
| Away (widget tests): the Ready and Failed messages, Open, See why | As 4.5 |
| Accessibility (ST-08 set), both themes, 200% text on 360 x 640 | Pass on the import screen and the Library |
| Goldens | Reading with progress; Cancelled; Failed with Try again |
| On the Nord, by hand | Progress on the largest corpus PDF; Cancel and Read again; Ready while on the Library tab; TalkBack |
| ST-08 to ST-19 and ST-26 tests and goldens | Still pass |

## 7. Messages

| Key | Words |
|---|---|
| `import.preparing` | Preparing document... |
| `import.readingPage` | Reading page {page} of {count} |
| `import.readingText` | Reading... |
| `import.ready` | Your document is ready. |
| `import.cancelled` | Reading cancelled. |
| `import.readAgain` | Read again |
| `import.tryAgain` | Try again |
| `import.failedAway` | Couldn't read {name}. |
| `import.seeWhy` | See why |

## 8. Acceptance criteria

1. Each import shows one plain status: Added, Reading, Ready, Failed or
   Cancelled (4.1).
2. Reading shows the page and a bar (4.2).
3. Cancel stops reading and offers Read again (4.3).
4. A failure that may not repeat offers Try again, which reads the kept
   copy without a new pick (4.4).
5. Reading that ends while the person is elsewhere says so, with Open or
   See why (4.5).
6. The checks in section 6 pass on Android, and the iOS build compiles.

## 9. Open questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | The PRD lists "Generating audio", "Processing audio" and "Your audio is ready". Should they show now? | **No.** Shravya speaks with the phone's engine and makes no audio file, so these would be untrue. The status list is built so they can be added with generated audio (Phase 3). |
| Q2 | Show the time left? The PRD says "where reliable". | **Not now.** Reading takes about 1 second per 120 pages on the Nord, so even 2,000 pages take some seconds, and a time left would flash and vanish. The page line says enough. It comes back with generated audio, which takes minutes. |
| Q3 | Keep an import that the phone cut short, and offer Try again at the next start? Or read on while Shravya is closed (a background service)? | **Neither, now.** Reading takes seconds, so the phone rarely closes Shravya in the middle of it, and starting again is quick. Both are worth it with generated audio (Phase 3). |
