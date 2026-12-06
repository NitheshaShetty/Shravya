# ST-16 · Go to page or section during playback: Spec

| | |
|---|---|
| **Story** | [ST-16](../../docs/story.md#st-16--go-to-page-or-section-during-playback) |
| **PRD** | 8.7 (Go to section, Go to page), 8.7.1 (the player's "Go to"; "must not discard the saved resume position"; "Return to where you were" for a short period) |
| **Design** | [design/README.md](../../design/README.md): `Player` (the `Go to` button in the bottom row; the "Jumped from page 57" banner with "Return to where you were") |
| **Depends on** | [ST-11](../ST-11-start-scope/spec.md) (section list, page field and its checks, scopes), [ST-13](../ST-13-tts-playback/spec.md) (reading, `startFrom`), [ST-14](../ST-14-player-screen/spec.md) (the player, moves while paused) |
| **Used by** | ST-17 (saves the resume position this story defines), ST-18 (library "Resume from…") |
| **Status** | Spec approved, 2026-12-06 |
| **Next** | plan.md (drafted) |

## 1. Why

While listening, people want to hear another part: the summary, a table on
page 80, a chapter a colleague mentioned. Today the player only moves 15
seconds or one section at a time. And after a big jump it is easy to lose
the place you were at. This story adds **Go to** in the player, and a way
back: **"Return to where you were"**. It also makes sure a quick look
elsewhere does not move the place Shravya will remember (ST-17 saves it).

## 2. Scope

**In:**
- A **Go to** button in the player, as in the mockup.
- A **Go to** sheet with a **Section** tab (the section list with pages) and
  a **Page** tab (a page number, checked as in ST-11).
- After a Go to, a banner **"Jumped from page 57"** with **"Return to where
  you were"**, for a short time (4.4).
- The **resume position**: where Shravya will say you are. A Go to does not
  change it until you keep listening at the new place (4.5).

**Out (later stories):**
- Saving the resume position across restarts, and resuming after a restart
  (ST-17). In ST-16 it lives while the document is open.
- The library's "Resume from…" (ST-18).
- The `Sleep` button (ST-19): still hidden.
- Go to from the lock screen or the notification.
- Dragging the progress bar to a page (ST-14 Q4): still not.
- Search in the text.

## 3. Terms

- **Jump:** a move made with Go to. Back and Forward 15 and the section
  buttons are **moves**, not jumps (Q3).
- **Where you were:** the start of the sentence being read (or the kept
  place, when paused) at the moment of the first jump.
- **Return window:** the time after a jump during which "Return to where you
  were" is offered.
- **Resume position:** the place Shravya will read from when you come back
  to the document (ST-17 saves it). Normally it follows reading. During a
  return window it stays at "where you were".

## 4. Requirements

### 4.1 The Go to button

1. In the player's bottom row, next to the speed, as in the mockup: an
   accent-filled button with a list icon and **"Go to"**. (`Sleep` stays
   hidden until ST-19.)
2. Shown in every reading state, and when nothing is being read yet (then a
   Go to starts there, paused).

### 4.2 The Go to sheet

1. Opens from the bottom, dark like the player, titled **"Go to"**.
2. Two tabs, **Section** and **Page**, as in ST-11. Section is first when
   the document has sections; with no sections only the Page tab shows,
   with ST-11's line "No sections were found in this document. Choose a
   page instead."
3. **Section tab:** the sections in reading order with their pages
   ("3. Pricing   p. 42"), sub-sections indented. The section being read is
   marked ("Now"), and the list opens scrolled to it. Long lists stay
   quick (ST-11 Q2). Tapping a section goes there at once.
4. **Page tab:** the field **"Go to page"** with the range under it ("Page
   1 to 120", DOCX "(approx.)", TXT "Virtual page"), the hint where the page
   is ("In 3. Pricing · PDF page 42 (printed 30)"), and ST-11's checks and
   message: **"Enter a page from 1 to N"**. The button reads **"Go to page
   42"**, disabled until the page is valid. The keyboard's Done key does the
   same.
5. A page with nothing to read goes to the next page that has some, with
   ST-13's note ("Page 2 has no text. Skipped.").
6. Closing the sheet without choosing changes nothing.

### 4.3 What a jump does

1. **Section:** reading goes to the section's first spoken block. **Page:**
   to the first spoken block of the page.
2. **Playing:** reading starts at the target. **Paused or not started:** the
   place moves there and stays paused (as ST-14's moves).
3. **The scope:** a target inside the kept scope keeps it. A target outside
   it (for example page 80 while playing "pages 10 to 25") reads from the
   target to the end of the document; Return brings the earlier scope back
   (Q2).
4. The player's lines show the new place at once.

### 4.4 Return to where you were

1. After a jump, a banner shows under the player's header, as in the
   mockup: **"Jumped from page 57"** and the button **"Return to where you
   were"**.
2. **Return** goes back to where you were: playing goes on playing there;
   paused stays paused there. The earlier scope comes back. The banner goes.
3. **How long:** the banner stays for **30 seconds of listening** at the
   new place (time spent playing; paused time does not count) (Q1). Then
   the window closes and the banner goes.
4. **Another jump during the window:** the banner stays, still pointing to
   the first place ("Jumped from page 57"), and the 30 seconds start again.
5. **A move during the window** (Back or Forward 15, a section button):
   allowed; the window goes on.
6. **Stop, the end of the scope, or leaving the player's document:** the
   window closes and the banner goes.
7. A screen reader hears "Jumped from page 57. Return to where you were,
   button" when the banner appears.

### 4.5 The resume position

1. Outside a return window, the resume position is the reading position
   (ST-13), as now.
2. **During a return window it stays at where you were.** Reading may be
   far away; the resume position does not move.
3. **When the window closes by time** (30 s of listening), the resume
   position moves to the reading position: you kept listening there.
4. **Return:** the resume position is where you were, as before.
5. **Stop or leaving during a window:** the resume position stays at where
   you were.
6. The resume position is shown nowhere in ST-16; it is what ST-17 saves.
   It is tested directly.

## 5. Edge cases

- **Go to the section or page being read:** reading starts that section or
  page again; it counts as a jump, with the banner.
- **Go to the sentence being read** (the same place): nothing changes and
  no banner.
- **Go to while reading has finished:** the place moves there, paused;
  Play reads from it.
- **Go to before anything was played:** paused at the target, with no
  banner: there is no "where you were" yet.
- **A failure after a jump** (ST-13's error): the window keeps its time;
  Return still works.
- **The app in the background during a window** (ST-15): the 30 seconds
  count while it reads in the background too.
- **A section starting mid-page:** "Jumped from page 57" names the page of
  where you were, not the section.
- **Large text (200%) and small screens:** the banner wraps to two lines;
  the sheet scrolls.

## 6. Checks and thresholds

| Measure | Threshold |
|---|---|
| Jumps (unit tests): section, page, a page with no text, playing, paused, not started, finished; inside and outside each ST-11 scope kind | As 4.3, every case |
| Return window (unit tests, fake clock): 30 s of playing closes it; paused time not counted; a second jump restarts it and keeps the first place; moves keep it; Stop and the end close it | As 4.4, every case |
| Resume position (unit tests) | As 4.5 in each case |
| Go to sheet (widget tests): both tabs, no sections, the page checks and messages, the current section marked, closing changes nothing | As 4.2 |
| Banner (widget tests): shown after a jump, Return, the time, live region | As 4.4 |
| Accessibility (ST-08 set), both app themes, 200% text on 360 x 640 | Pass on the player with the banner, and on the sheet (both tabs) |
| Goldens | The player with the banner; the sheet, Section and Page tabs |
| On the Nord, by hand | Go to a section and a page while playing and paused; Return; the banner going after 30 s; TalkBack |
| ST-08 to ST-15 tests and goldens | Still pass |

## 7. Errors

Only ST-11's page message. No new errors: a target with nothing to read is
passed over as in 4.2.5.

## 8. Acceptance criteria

1. "Go to" in the player opens the section list and a page field, checked
   as in ST-11 (4.1, 4.2).
2. A jump moves reading to the section or page, playing or paused (4.3).
3. After a jump, "Return to where you were" is offered for 30 seconds of
   listening, and goes back there (4.4).
4. A jump does not change the resume position until you keep listening at
   the new place (4.5).
5. The checks in section 6 pass on Android, and the iOS build compiles.

## 9. Open questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | How long is "Return to where you were" offered? | **30 seconds of listening at the new place.** Long enough to hear what you jumped to and decide; short enough that the banner does not stay. Counting only playing time means a pause (to read the screen, to take a call) does not use it up. This is also the moment the new place becomes the resume position: "you kept listening". |
| Q2 | Go to a place outside the kept scope (a "Section only" or a page range)? | **Allow it, and read from there to the end of the document; Return brings the scope back.** Go to is a deliberate choice, so it should not be blocked by an earlier "stop at page 25". The alternative, offering only places inside the scope, would hide most of the document with no reason given. |
| Q3 | Do Back and Forward 15 and the section buttons offer Return too? | **No: only Go to.** They are small steps that undo each other (Back undoes Forward; Previous undoes Next), and a banner after every press would be noise. They also move the resume position as reading does. |
| Q4 | Where does Go to live, and how does it look? | **As in the mockup:** a filled "Go to" button in the bottom row beside the speed (Sleep hidden until ST-19), opening a sheet with ST-11's Section and Page tabs, without ST-11's "stop" option. The banner sits under the header, as the mockup draws it. |
| Q5 | Several jumps in a row: where does Return go? | **To the first place,** before any of the jumps. People jump around to look for something, then want to get back to where they were listening, not to the last place they looked. |
