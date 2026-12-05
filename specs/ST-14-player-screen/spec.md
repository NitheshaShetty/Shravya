# ST-14 · Audio player screen: Spec

| | |
|---|---|
| **Story** | [ST-14](../../docs/story.md#st-14--audio-player-screen) |
| **PRD** | 8.7 (basic controls, speed, "Previous section and Next section must follow the same section list"), 9.7 (player screen) |
| **Design** | [design/README.md](../../design/README.md): `Player` (Text / Wave switch; dark in both themes) |
| **Depends on** | [ST-11](../ST-11-start-scope/spec.md) (the kept scope, the section list), [ST-12](../ST-12-voice-selection/spec.md) (the document voice), [ST-13](../ST-13-tts-playback/spec.md) (reading, the position, `startFrom`, speed, the listening bar) |
| **Used by** | ST-15 (lock screen and headphone buttons call the same skip and section actions), ST-16 (Go to, "Return to where you were"), ST-19 (Sleep) |
| **Status** | Spec approved, 2026-12-05 |
| **Next** | plan.md (drafted) |

## 1. Why

ST-13 made Shravya speak, but its controls are a small bar under the text:
Play, Pause, Stop and the speed. Listening to a long document needs more.
The user wants to hear the last bit again, skip ahead, jump to the next
chapter, and see where they are at a glance. Some want to read along;
others want a calm screen. This story adds the player screen from the
design, built on ST-13's reading.

## 2. Scope

**In:**
- **The player screen**, full screen and dark in both app themes, as in
  the `Player` mockup.
- **Play / Pause**, **back and forward 15 seconds**, **previous and next
  section**, and the **speed** (ST-13's steps).
- **Where you are:** "Section 3 of 5", the section name, the document title,
  "Page 42 of 120", and a progress bar.
- **Text / Wave switch:** Text shows the text with the sentence being read
  highlighted; Wave shows an animation that stops when reading pauses. The
  choice is kept on the phone.
- **Reduced motion:** with the phone's "remove animations" setting on, the
  wave does not move.
- **Opening and closing:** the listening bar opens the player; the player
  closes back to the preview, and reading goes on.

**Out (later stories):**
- Go to page or section, "Jumped from page 57" and "Return to where you
  were" (ST-16). The `Go to` button and the banner in the mockup are not
  shown until then.
- Sleep timer (ST-19). The `Sleep` button is not shown until then.
- Dragging the progress bar to seek (Q4).
- Background, lock screen, notification and headphone buttons (ST-15).
- Saving the position across restarts, and opening the player from the
  library (ST-17, ST-18).
- A cover picture (PRD 9.7): documents have none yet.

## 3. Terms

- **Spoken text, sentence, position, speed:** as in ST-13.
- **Section list:** the sections the "Start from" card lists (ST-11), in the
  same order. Previous and next section move along this list.
- **Scope edges:** where the kept scope (ST-11) starts and ends. For
  "Section only" and a page range, both edges are the scope's. For "Start
  from a section or page" and the whole document, the start edge is the
  document's start (PRD 8.7.1: "Earlier content stays available and the
  user can navigate back to it") and the end edge is the document's end.
- **Reading rate:** how many characters of spoken text one second of speech
  covers: **15 characters a second at 1.0x**, times the speed (Q1).

## 4. Requirements

### 4.1 Opening and closing

- **Play** in the listening bar starts reading and opens the player (Q2).
- Tapping the listening bar's "where" line ("Page 3 of 12 · 2. Market")
  opens the player while reading, paused, finished or failed.
- The player covers the whole screen, the bottom tabs too.
- **Minimise** (the down arrow, top left) and the phone's Back close the
  player. Reading goes on, and the preview shows the listening bar, as in
  ST-13.
- Leaving the preview still stops reading (ST-13 Q3). The player is part of
  the preview, so opening it does not count as leaving.

### 4.2 Where you are

From the top, as in the mockup:
- "Section 3 of 5" (the place in the section list), then the section name as
  the heading. A document with no sections shows the document title as the
  heading and no "Section" line.
- "Q3 Product Spec · Page 42 of 120": the title, then the page as ST-13's
  bar says it ("about" and "virtual" pages included).
- A **progress bar** for the scope: how far the current page is between the
  scope's first and last page. Under it, on the left "Page 42", on the right
  where the current section ends ("Section ends p. 70"), or "Ends p. 25" for
  a page range, or nothing for a document with no sections.
- The **voice** and **Stop** are in the "More options" menu (top right):
  "Read by Aditi · English (India)" as a line, and "Stop reading". Stop
  closes the player and goes back to the preview with Play (Q3).
- These update as the position moves, at least once a sentence.

### 4.3 Text view

- A panel with the text around the current position: the block being read,
  with a little of the block before and after.
- The **sentence being read** is highlighted (the accent colour, white text,
  as in the mockup). The rest is dimmer. Sentences are ST-13's.
- The panel keeps the highlighted sentence in view as reading moves on, by
  scrolling. The user can scroll the panel; it comes back to the sentence at
  the next sentence.
- Paused, the highlight stays on the sentence that Resume will read.

### 4.4 Wave view

- A round frame with 21 bars, as in the mockup, and the sentence being read
  as plain text under it.
- While reading, the bars rise and fall. **Paused, stopped, finished or
  failed, the bars stop** (they stay still at their resting heights).
- **Reduced motion** (Android "Remove animations", iOS "Reduce Motion"):
  the bars never move. Everything else works the same.
- The bars are decoration: screen readers skip them and read the sentence.

### 4.5 The Text / Wave switch

- Two buttons at the top: **Text** and **Wave**. The chosen one is filled.
- The choice is kept on the phone and used for every document. The first
  choice is **Wave**, as in the mockup.

### 4.6 Play and pause

- One large button: Pause while reading; Play otherwise. It does what the
  listening bar's buttons do (ST-13 4.4): Resume after a pause, Play again
  after the end, and try again after a failure.

### 4.7 Back and forward 15 seconds (the story's note)

The phone's speech engine has no clock to seek in. "15 seconds" is turned
into an amount of text:

- **Distance:** 15 seconds × the reading rate = **225 characters at 1.0x**
  (450 at 2.0x, 113 at 0.5x, rounded) of spoken text.
- **Back 15:** count that distance back from the start of the sentence being
  read, across blocks and pages, and start at the **start of the sentence
  that holds that point**. It always goes back at least one sentence, unless
  it is at the start edge already.
- **Forward 15:** count that distance forward from the position, and start
  at the **first sentence start at or after that point**. It always goes
  forward at least one sentence.
- **At the edges:** back past the start edge starts at the start edge.
  Forward past the end edge finishes, as reaching the end does (ST-13).
- **Pages with no text** are not counted and are skipped, as in ST-13.
- **Paused:** the position moves, reading stays paused, and Resume starts
  there. **Playing:** reading goes on from the new place at once.
- **Quick taps** add up: three taps of Back 15 in a row go back 45 seconds,
  with one restart after the last tap (as ST-13 does for speed).

### 4.8 Previous and next section

- **Next section:** start at the next section in the section list.
  Turned off in the last section, or when the next section is past the end
  edge.
- **Previous section:** if more than 3 seconds of the current section have
  been read, start this section again; otherwise start the section before.
  Turned off in the first section when less than 3 seconds have been read.
  It never goes before the start edge.
- "3 seconds" is 45 characters at 1.0x, by the reading rate.
- A document with no sections: both buttons are turned off.
- Paused or playing, and quick taps: as for 15 seconds.

### 4.9 Speed

- The speed button ("1.25x") opens ST-13's seven steps. Same speed, same
  saving, same restart at the current sentence.

### 4.10 Notes and errors

- The skipped-page note, "Finished pages 10 to 25." and the failure lines
  from ST-13 show in the player too, under the progress bar, and are read
  by screen readers.

### 4.11 Look

- **Dark in both themes:** the player always uses the mockup's dark colours
  (background `#1B1A2E`, panel `#242240`, amber `#E8A33D` for the section
  line), even when the app is light. The status bar icons are light.
- The colours become design tokens; screens never type colours (ST-08 rule).
- Touch targets at least 48 × 48. Text at 200% fits: the screen scrolls
  instead of cutting text.

## 5. Edge cases

- **A scope of one sentence:** Back and Forward 15 start it again or finish.
- **A section with one short sentence:** Previous goes to the section before
  (less than 3 seconds read).
- **Speed changed, then Back 15:** the distance uses the new speed.
- **Back 15 into a page with no text:** that page is skipped going back, as
  going forward.
- **Very long sentence** (ST-13 cuts it into pieces): 15 seconds lands on a
  piece's start, since the pieces are where reading can start.
- **Section starts in the middle of a page:** next section starts at the
  section's first spoken block, not the page's top.
- **The player open when reading fails or the voice disappears:** the
  failure line shows; Play tries again (ST-13).
- **The preview goes away under the player** (it cannot today, but in case):
  the player closes.
- **Hindi:** the reading rate is a guess for all languages; Hindi may land a
  little off. 15 seconds is a rough step anyway (Q1).

## 6. Checks and thresholds

| Measure | Threshold |
|---|---|
| Skip math (unit tests): back and forward at each speed, across blocks and pages, pages with no text, scope edges for each ST-11 scope kind, at least one sentence, quick taps | Lands on the sentence 4.7 names, every case |
| Section moves (unit tests): next, previous with less and more than 3 s read, first and last section, no sections, scope edges | As 4.8, every case |
| Player screen (widget tests): open from Play and from the bar, minimise and Back keep reading, each reading state, labels update with the position, More menu, Stop | As 4.1 to 4.6 |
| Text view | The highlight covers exactly the sentence being read; follows; stays when paused |
| Wave view | Moves while reading; still when paused, finished or failed; never moves with reduced motion |
| Switch | Kept after a restart; Wave first |
| Accessibility (ST-08 set), both app themes, 200% text on 360 x 640 | Pass on the player in each state, Text and Wave |
| Goldens | Player, Text and Wave, with the app in light and in dark (looks the same: dark) |
| On the Nord, by ear and stopwatch | Back 15 and Forward 15 at 1.0x move 10 to 20 seconds of speech; sections move to the right heading |
| On the Nord, profile mode | The wave and the text follow keep frames under 16 ms |
| ST-08 to ST-13 tests and goldens | Still pass |

## 7. Errors

No new errors. ST-13's lines are shown in the player (4.10).

## 8. Acceptance criteria

1. The player has Play/Pause, back and forward 15 seconds, previous and
   next section, speed, and shows the current section and "Page X of N"
   (4.2, 4.6 to 4.9).
2. A Text / Wave switch: Text highlights the sentence being read; Wave shows
   an animation that pauses with playback. The choice is remembered (4.3 to
   4.5).
3. The Wave animation respects the phone's reduced-motion setting (4.4).
4. It works with the app in both themes, and the player itself stays dark
   (4.11).
5. "15 seconds" is defined by an amount of text, as in 4.7, and lands as
   it says.
6. The checks in section 6 pass on Android, and the iOS build compiles.

## 9. Open questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | How is "15 seconds" measured with no audio clock? | **A fixed reading rate: 15 characters a second at 1.0x, times the speed** (about 150 words a minute in English), landing on a sentence start. Simple, the same every time, and easy to test. Measuring the voice's real rate while it reads is possible later if the Nord check shows it is far off. |
| Q2 | Does Play in the preview open the player? | **Yes.** Play starts reading and opens the player, the way most listening apps do. Minimise goes back to the text, with the listening bar as a small player. |
| Q3 | Where do the voice name and Stop go? The mockup has no place for them. | **In the "More options" menu** (the mockup's `⋯`): the voice as a line, and "Stop reading". The main screen stays as designed. |
| Q4 | Can the user drag the progress bar to seek? | **Not in ST-14.** Dragging would jump to a page: that is "Go to page", which comes with ST-16 along with "Return to where you were". In ST-14 the bar shows progress only. |
| Q5 | What about the mockup's `Sleep` and `Go to` buttons and the "Jumped from" banner? | **Not shown until their stories** (ST-19, ST-16). No buttons that do nothing. The speed button stays where it is in the mockup. |
