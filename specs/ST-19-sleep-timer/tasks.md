# ST-19 · Sleep timer: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) |
| **Plan** | [plan.md](plan.md) |
| **Status** | Approved, 2026-12-08. Done, 2026-12-08. |

Pushes are asked first. **(you)** marks steps that need you.

## A. Reading

- [x] **A1. Volume and the fade:** plan 3.1, 3.2.
  - **Check:** unit tests for spec 4.4.
- [x] **A2. Stop at the end of the section:** plan 3.3.
  - **Check:** unit tests for spec 4.5.
  - 2026-12-08: A1 and A2 done. The engine takes a new volume only with the
    next text, so the fade goes sentence by sentence.

## B. The timer

- [x] **B1. The controller:** plan 3.4.
  - **Check:** unit tests for spec 4.3 to 4.6, with fake time.

## C. The screen

- [x] **C1. The button and the sheet:** plan 3.5, strings.
  - **Check:** widget tests for spec 4.1, 4.2.
- [x] **C2. Accessibility and golden cases.**
  - **Check:** the ST-08 set; 200% on 360 x 640.
  - 2026-12-08: B1, C1 and C2 done. The full suite passes on the PC (887
    tests; goldens wait for Linux). Three buttons fit one row at 390 wide.

## D. CI and phone

- [x] **D1. (you) Push, asked first;** goldens made, checked, committed.
  - **Check:** the `app` run is green.
  - 2026-12-08: green (run 48101760702).
- [x] **D2. On the Nord, screen locked:** a 2-minute timer, 5 times.
  - **Check:** stops within 15 s of its time, 5 of 5.
  - 2026-12-08: 5 of 5, 0.1 to 4.6 s after the time
    (`app/tool/nord_sleep_test.sh`).
- [x] **D3. (you) On the Nord by hand:** the fade, End of section, Play
  after, TalkBack.
  - 2026-12-08: the user checked it: ok.
- [x] **D4. (you) iOS build,** asked first.
  - 2026-12-08: passed (run 48103592473), with the new app icon too.

## E. Close

- [x] **E1. README, `CLAUDE.md`, `verification.md`, story table.**
