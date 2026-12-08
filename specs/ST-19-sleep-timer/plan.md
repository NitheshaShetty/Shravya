# ST-19 · Sleep timer: Plan

| | |
|---|---|
| **Spec** | [spec.md](spec.md), approved 2026-12-08 |
| **Status** | Approved, 2026-12-08 (the user approved the spec, plan and tasks together: "approve all") |

## 1. Approach in one paragraph

A **sleep timer controller** holds the choice and counts listening time. It
does not speak or stop by itself: it asks the **reading controller** (ST-13)
to fade, or to stop at the end of the section. The reading controller knows
where sentences and sections start, so it does both at the right place and
ends as a normal pause. ST-15 (lock screen) and ST-17 (the saved place)
then work with no change.

## 2. Packages

`clock` (its stopwatch can be moved by tests) and, for tests,
`fake_async`. Both are from the Dart team and already come with Flutter's
test tools.

## 3. Key design

### 3.1 Volume

`VoiceEngine.enqueue(text, {volume = 1})`. `flutter_tts` takes a volume for
the next piece of text. The engine sets it only when it changes. Voice
samples always use 1.

### 3.2 The fade (`reading_controller.dart`)

- `fadeOut(level)`: `level()` gives the volume of the next sentence, or
  null when the time is up.
- Normally three chunks of up to 400 characters wait in the engine, which
  is too much for a fade. So at the next sentence start, reading starts
  again there with **one sentence at a time**. The status stays "playing".
- Before each sentence, `level()` is asked. Null pauses reading, with the
  place where the fade began.
- `stopFade()` goes back to normal from the sentence being read.
- Pause, Stop, a move, a jump, a speed change and a failure end the fade.
- `sleepNow()` is the cut after 15 seconds.

### 3.3 The end of a section

- `stopAtSectionEnd`: a chunk of a later section is held back, not given to
  the engine. When the last chunk before it ends, reading pauses at the
  held chunk. Chunks never cross a section start.
- Chunks already in the engine when the choice is made are checked as each
  one ends.

### 3.4 The timer (`lib/src/sleep/sleep_timer.dart`)

- `SleepChoice`: `SleepMinutes(n)` or `SleepSection`.
- A stopwatch runs while the status is "playing". A one-second tick updates
  the time left, asks for the fade at 30 seconds and the cut at 15 seconds
  over.
- Idle and finished turn it off. `ShravyaApp` keeps it running when the
  player is closed.
- Volume in the fade: 80% down to 20%.

### 3.5 The screen (`lib/src/sleep/sleep_sheet.dart`)

The Sleep button goes between the speed and Go to. The sheet follows Go
to's look and uses ST-11's number field for Custom.

## 4. Tests

| # | Criterion | Tests |
|---|---|---|
| 1, 2 | Sheet, time left | Widget: every row, Custom's checks, Turn off, no sections, the button's words |
| 3, 4 | Counting, fade, section, place | Unit, with fake time and the fake engine: every case in spec 6 |
| 5 | Section 6 | Accessibility, goldens, the full suite, the Nord with the screen locked, iOS build in CI |

## 5. Risks

| Risk | What we do |
|---|---|
| A small gap or blip when the fade begins | Listen on the Nord |
| Timers held back with the screen locked | ST-15's media service keeps the app awake while playing; timed on the Nord |
