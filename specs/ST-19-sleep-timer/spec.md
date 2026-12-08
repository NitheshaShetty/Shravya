# ST-19 · Sleep timer: Spec

| | |
|---|---|
| **Story** | [ST-19](../../docs/story.md#st-19--sleep-timer) |
| **PRD** | 8.7 (Sleep timer) |
| **Design** | [design/README.md](../../design/README.md): `Player` (the `Sleep` button in the bottom row, between the speed and `Go to`). The sheet has no mockup |
| **Depends on** | [ST-14](../ST-14-player-screen/spec.md) (the player), [ST-15](../ST-15-background-playback/spec.md) (reading with the screen locked), [ST-16](../ST-16-go-to/spec.md) (Go to, the sheet style), [ST-17](../ST-17-save-resume/spec.md) (the saved place) |
| **Status** | Draft, 2026-12-08. Waiting for approval |
| **Next** | plan.md |

## 1. Why

People listen in bed. Without a timer, reading goes on after they fall
asleep, the battery runs down, and the place is lost many pages later. The
sleep timer lowers the voice, stops reading, and keeps a place that is easy
to go on from.

## 2. Scope

**In:**
- The **Sleep** button in the player, as in the mockup.
- A sheet with 15, 30, 45 and 60 minutes, End of section, and Custom.
- The time left, shown in the player.
- A fade, then a stop, with the place saved. It works with the screen
  locked.

**Out:**
- Setting or seeing the timer on the lock screen or in the notification.
- Starting a timer by itself every night.
- Shaking the phone for more time.
- Remembering a running timer after the app is closed or killed.

## 3. Terms

- **Time timer:** a number of minutes.
- **Section timer:** "End of section".
- **Fade:** the last part of a time timer, when the voice gets quieter.

## 4. Requirements

### 4.1 The Sleep button

1. In the bottom row, between the speed and Go to: an outlined button with
   a moon icon.
2. It reads **"Sleep"** when no timer is set, the time left (**"14:32"**)
   with a time timer, and **"Section"** with a section timer.
3. It can be used in every reading state. A timer set while nothing is
   being read waits, and starts counting at Play.
4. To a screen reader: "Sleep timer, off", "Sleep timer, 14 minutes left"
   or "Sleep timer, end of section". The countdown is not read out by
   itself.

### 4.2 The sheet

1. Opens from the bottom, dark like the player, titled **"Sleep timer"**.
2. Rows: **15 minutes, 30 minutes, 45 minutes, 60 minutes, End of section,
   Custom**. A tap sets the timer and closes the sheet.
3. The choice in use is marked. While a timer is set, **"Turn off"** shows
   at the top, with the time left.
4. **Custom** opens a field for minutes, **1 to 180**. The button reads
   "Set 20 minutes" and is off until the number is valid. The message for a
   wrong number is **"Enter 1 to 180 minutes"**. The keyboard's Done key
   does the same as the button.
5. **End of section** is not shown when the document has no sections.
6. A new choice replaces the old one and starts from its full time.
   Closing the sheet changes nothing.

### 4.3 Counting

1. A time timer counts **only while reading**. Pause, a call or a failure
   holds it; Play goes on with the time that was left (Q1).
2. It counts the same in the background and with the screen locked.
3. Speed changes, Back and Forward 15, the section buttons and Go to do not
   change the time left.

### 4.4 When a time timer ends

1. In about the last **30 seconds**, the voice gets quieter, sentence by
   sentence. The phone's own volume is not touched.
2. When the time is up, reading stops **at the end of the sentence**, so it
   can run a few seconds over. A sentence still going after 15 seconds is
   cut.
3. Reading is then **paused**. The timer is off and the button says
   "Sleep" again.
4. **The place** is where the fade began, so the quiet part is heard again
   (Q2). It is saved as ST-17 saves it.
5. The next Play reads at the normal volume, with no timer.
6. Pause, a move, a Go to, a speed change or a new timer during the fade
   brings the normal volume back. If a fade's time is still running, it
   starts again from the new place.

### 4.5 When a section timer ends

1. Reading stops at the end of the section being read: just before the next
   section in the list, sub-sections included (as the Next section button).
2. There is **no fade**: the end of the section is heard in full (Q3).
3. Reading is paused at the start of the next section. The timer is off.
4. After a Go to or a section button, it follows the section now being
   read.
5. If the section is the last one, or what was chosen in "Start from" ends
   first, reading ends as usual ("Finished").

### 4.6 What turns the timer off

Turn off, the timer ending, Stop, the end of the document or of the chosen
part, opening another document, deleting the open one, and closing the app.

## 5. Edge cases

- **Less than 30 seconds of text left when the fade is due:** reading
  simply finishes.
- **The "Return to where you were" time is running when a timer ends:**
  ST-16's rule stays: the saved place is where you were.
- **Text before the first section:** "End of section" stops at the first
  section.
- **A voice that ignores volume:** reading still stops on time, without
  the fade.
- **The voice fails during the fade:** ST-13's message; the next Play is at
  normal volume.
- **Large text (200%) on a small screen:** the three buttons wrap or
  stack; nothing is cut off.

## 6. Checks and thresholds

| Measure | Threshold |
|---|---|
| Counting (unit tests, fake clock): playing, paused, failed, set before Play, replaced, turned off | As 4.3, every case |
| The end of a time timer (unit tests): quieter steps, the sentence end, the 15 s cut, the place, normal volume after, each action during the fade | As 4.4, every case |
| A section timer (unit tests): next section, sub-section, after a Go to, the last section, a page range, before the first section | As 4.5, every case |
| Turning off (unit tests) | Every case in 4.6 |
| Button and sheet (widget tests): each label, each row, Custom's checks, no sections, Turn off | As 4.1 and 4.2 |
| Accessibility (ST-08 set), both app themes, 200% text on 360 x 640 | Pass on the player with a timer, the sheet and Custom |
| Goldens | The player with a timer running; the sheet; Custom. The older player goldens change (a third button) |
| On the Nord, screen locked | A 2-minute timer stops within 15 s of its time, 5 of 5 |
| On the Nord, by hand | The fade is heard; End of section; Play goes on from the right place; TalkBack |
| ST-08 to ST-18 tests and goldens | Still pass |

## 7. Errors

Only "Enter 1 to 180 minutes".

## 8. Acceptance criteria

1. The sheet offers 15, 30, 45 and 60 minutes, the end of the section, and
   a custom time (4.2).
2. The player shows the time left (4.1).
3. A time timer fades the voice and stops reading, with the screen locked
   too (4.3, 4.4). A section timer stops at the end of the section (4.5).
4. The place is saved, and Play goes on from it (4.4, 4.5).
5. The checks in section 6 pass on Android, and the iOS build compiles.

## 9. Open questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | Does the timer run while paused? | **No.** "30 minutes" then means 30 minutes of listening. When paused there is nothing to stop. |
| Q2 | Where does Play go on from after a time timer? | **Where the fade began,** about 30 seconds back. The quiet words are easy to miss, and Go to or Back 15 can go back further. |
| Q3 | Does "End of section" fade too? The story says playback fades out. | **No fade.** People choose it to hear the section's end. Reading stops at a natural point, so there is no sudden cut. |
| Q4 | How long can a custom time be? | **1 to 180 minutes.** |
| Q5 | How smooth is the fade? | **In steps, one per sentence.** The phone's speech engine takes a new volume only when it starts a new piece of text. A smooth fade would mean turning down the phone's own volume, which also changes other apps and may not come back if the app is killed. |
