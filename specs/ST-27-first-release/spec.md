# ST-27 · The first version (1.0): build, test everything, fix: Spec

| | |
|---|---|
| **Status** | Draft, 2026-12-13 |
| **Depends on** | ST-01 to ST-20, ST-25, ST-26 |
| **Phase** | 1 |

## 1. Why

Every Phase 1 story is done. Each was checked on its own, on the Nord.
Nobody has yet used the whole app from start to end as one product, on
more than one phone, with many real documents. That is where the
remaining problems hide: two features that clash, a phone that behaves
differently, a document that reads badly.

This story makes **version 1.0**, tests all of it in one planned round,
and fixes what the round finds. The store release comes after, as ST-28
(a paused draft).

## 2. Scope

**In:**
- Version **1.0.0** in the app, and the last pieces any shared version
  needs: the open-source licences screen and the policy's blanks (4.1).
- A written **test checklist** for the whole app (4.2).
- **Test rounds** on the Nord and the Pixel 10a, with real documents
  (4.3).
- An **issue list**, sorted by how bad each issue is, and the fixes (4.4).
- Optionally, a few other people trying it (Q3).

**Out:**
- Google Play, the signing key, the listing: ST-28.
- iPhone testing: there is no iPhone here; the iOS build keeps being
  checked in CI. (Q4)
- New features. An issue that needs a new feature is written down for
  later, not built here.

## 3. Terms

- **Test build:** a release APK made on this PC, numbered 1.0.0+1, +2,
  and so on. Each fix round gives a new number, so it is always clear
  which build was tested.
- **Blocker / Major / Minor:** how bad an issue is (4.4).

## 4. Requirements

### 4.1 The version itself (Claude)

1. `pubspec.yaml`: `1.0.0+1`. Settings shows "Version 1.0.0 (1)".
2. **Open-source licences:** a row in Settings opening Flutter's licence
   page. The fonts' licences are registered already; PDFium's licence
   (BSD) must show too. The licences require this in any copy shared with
   others.
3. **The policy's blanks** (ST-25 C4): publisher name, contact email,
   date. For a build only you test, they can wait until ST-28 (Q2).

### 4.2 The checklist (Claude writes, you approve)

`specs/ST-27-first-release/checklist.md`: short steps with the expected
result, one line each, grouped as a person uses the app:

1. **First start:** fresh install, empty Home, empty Library, theme.
2. **Import:** PDF, Word, text, pasted text; from Files, from Downloads,
   from another app's Share (if supported); a big file; a locked PDF; a
   scanned PDF; an empty file; a damaged file; a file that isn't a
   document; Cancel and Read again.
3. **Preview and Start from:** sections, pages, a range, "only this
   section".
4. **Voices:** default voice, per document, samples, a missing voice,
   Get more voices, Indian languages.
5. **Listening:** play, pause, speed, jumps, Text and Wave views, Go to and
   Return, the end of a document.
6. **Background:** screen locked, lock screen controls, headphone buttons,
   a call, an alarm, another app's sound, Bluetooth.
7. **Resume:** stop and continue, kill the app, restart the phone, the
   Continue listening card.
8. **Library:** many documents, filter, sort, search, rename, favourite,
   delete, Resume from.
9. **Sleep timer:** each choice, the fade, with the screen locked.
10. **Settings and privacy:** theme, policy, licences, version.
11. **Phone conditions:** TalkBack, 200% text, dark theme, landscape (if
    supported), little free space, battery saver, no internet (the app
    must not care), an update over an older build keeps everything.

The automated phone tests in `app/tool/` run as part of it (Claude, over
adb), but each removes the app from the phone, so they run first, before
the hand checks.

### 4.3 The test rounds

- **Round 1:** the whole checklist on the **Nord** (reference phone) and
  the **Pixel 10a** (never checked yet, a newer Android). Claude runs the
  adb parts and whatever can be checked from the PC; you do the hand
  checks and TalkBack.
- **Documents:** a set of real, varied documents: long and short, Indian
  languages, tables, two columns, footnotes. The corpus already in the
  repo is public; your own documents stay on the phone, and their names
  or contents never go into the repo or the issue list.
- **Later rounds:** after the fixes, a new build; the failed lines and
  the areas the fixes touched are checked again. The last round runs the
  whole checklist once more on the final build.

### 4.4 Issues and fixes

- Each problem goes into `specs/ST-27-first-release/issues.md`: a number,
  what happened, the steps, the phone, the build, and how bad it is.
  Screenshots stay local (they may show personal data). GitHub issues
  only if you want them (Q5).
- **Blocker:** crash, lost data, wrong place saved, can't import or
  listen. **Major:** a feature works wrong or confusingly, or fails with
  TalkBack. **Minor:** looks, wording, small annoyances.
- **Fixing:** small fixes go in as `ST-27: fix #N` commits, each with a
  test where one can be written. A fix that is really a new feature or a
  big change becomes its own story.
- **Done when:** no Blocker or Major is open, and the last round passes on
  the final build. Minors are fixed or written down for later.

## 5. Order

1. 4.1 (version, licences) → test build 1.0.0+1.
2. The checklist, approved by you.
3. Round 1 on both phones → issues list.
4. Fixes → build +2 → round 2. Repeat until done.
5. Verification, notes, story table. Then ST-28 can start whenever you
   choose.

## 6. Checks

- Each test build passes CI (all tests, goldens, the iOS build, the
  permission check: no internet).
- The checklist's results are recorded per build and per phone.

## 7. Acceptance criteria

1. Version 1.0.0 shows in Settings, with the open-source licences.
2. The checklist exists and was approved.
3. The whole checklist passed on the Nord and the Pixel 10a, on the final
   build.
4. No Blocker or Major issue is open; every issue found is fixed or
   written down with a reason.

## 8. Open questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | Call it 1.0.0 now, or 0.9 until the tests pass? | **1.0.0, build numbers counting up.** The version stays 1.0.0; the build number says which test build it is. |
| Q2 | Fill in the policy's blanks now or at ST-28? | **At ST-28,** unless other people test it (Q3): then before they get it. |
| Q3 | Only you, or a few friends too? | **You first (round 1), then 3 to 5 people** with different phones for round 2. They get the APK through a temporary GitHub pre-release (as before), asked first. Note: a store version later will not install over these test builds (different signature); they uninstall first. |
| Q4 | iPhone? | **Not in this story.** No iPhone here. If you can borrow one, it can be tested through ST-28's iOS part. |
| Q5 | Issue list in the repo, or GitHub issues? | **In the repo** (`issues.md`): quicker, and the repo is public, so details are kept short and free of personal data. GitHub issues only for things left for later. |
