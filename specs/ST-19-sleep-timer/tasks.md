# ST-19 · Sleep timer: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) |
| **Plan** | [plan.md](plan.md) |
| **Status** | Approved, 2026-12-08. In progress. |

Pushes are asked first. **(you)** marks steps that need you.

## A. Reading

- [ ] **A1. Volume and the fade:** plan 3.1, 3.2.
  - **Check:** unit tests for spec 4.4.
- [ ] **A2. Stop at the end of the section:** plan 3.3.
  - **Check:** unit tests for spec 4.5.

## B. The timer

- [ ] **B1. The controller:** plan 3.4.
  - **Check:** unit tests for spec 4.3 to 4.6, with fake time.

## C. The screen

- [ ] **C1. The button and the sheet:** plan 3.5, strings.
  - **Check:** widget tests for spec 4.1, 4.2.
- [ ] **C2. Accessibility and golden cases.**
  - **Check:** the ST-08 set; 200% on 360 x 640.

## D. CI and phone

- [ ] **D1. (you) Push, asked first;** goldens made, checked, committed.
  - **Check:** the `app` run is green.
- [ ] **D2. On the Nord, screen locked:** a 2-minute timer, 5 times.
  - **Check:** stops within 15 s of its time, 5 of 5.
- [ ] **D3. (you) On the Nord by hand:** the fade, End of section, Play
  after, TalkBack.
- [ ] **D4. (you) iOS build,** asked first.

## E. Close

- [ ] **E1. README, `CLAUDE.md`, `verification.md`, story table.**
