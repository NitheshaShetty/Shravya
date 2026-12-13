# ST-25 · Privacy policy and "stays on your phone": Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) |
| **Plan** | [plan.md](plan.md) |
| **Status** | Approved, 2026-12-13; built, waiting on C4 |

Pushes are asked first. **(you)** marks steps that need you.

## A. The policy in the app

- [x] **A1. The policy file and its copy:** the header as a list, the
  backup paragraph; `app/assets/privacy_policy.md`; the copy test (plan
  3.1).
  - **Check:** the copy test passes, and fails when one file changes.
  - **2026-12-13:** done. The policy now says documents are left out of
    backups, and only the "Needs internet" voice can involve the internet;
    the deletion line and the "Facts checked" notes match. The copy test
    failed with one extra line in the copy (message names the copy
    command), then passed again.
- [x] **A2. The parser:** `policy_text.dart` (plan 3.2).
  - **Check:** unit tests: comments, headings, bullets, paragraphs, bold,
    the effective date; the real policy parses with nothing unknown.
  - **2026-12-13:** done. `policy_text_test.dart`, 9 tests (11 with the
    copy test); analyze clean. The effective date is read from the
    "Effective" bullet (today "[date]", filled in at C4).
- [x] **A3. The screen and Settings:** `policy_screen.dart`, the route,
  the Privacy section; strings (plan 3.3, 3.4, 3.9).
  - **Check:** widget tests for spec 4.1 and 4.2; Back to Settings; a
    load failure shows the link.
  - **2026-12-13:** done. `policy_screen_test.dart`, 6 tests; the full
    suite passes (993, 52 goldens skipped), analyze clean. The row's
    screen reader label needed `container: true`: without it, the whole
    section ran together into one spoken line. The public link is
    `privacyPolicyUrl`, the GitHub page of the policy.

## B. Backups and the guard

- [x] **B1. Android backup rules:** the two XML files and the manifest
  (plan 3.5).
  - **Check:** `backup_rules_test.dart`: `imports/` left out in all three
    places, nothing else.
  - **2026-12-13:** done. 4 tests pass. Checked first that path_provider's
    support folder is Android's files folder (`getFilesDir`), so the rule
    is `domain="file" path="imports/"`. The release build (B3) checks that
    Android accepts the files.
- [x] **B2. iPhone "do not back up":** the Swift channel,
  `BackupExclusion`, called from `ImportStore.open` (plan 3.6).
  - **Check:** unit tests with a fake channel: iOS calls it with the
    imports path, Android doesn't, errors are swallowed.
  - **2026-12-13:** done. `backup_exclusion_test.dart`, 5 tests (26 privacy
    tests); import tests still pass; analyze clean. `ImportStore.open` now
    makes the imports folder at start (it used to appear with the first
    import) and marks it each time; a missing native side or an error is
    swallowed. The Swift (about 25 lines in `AppDelegate.swift`) is
    checked only by the iOS build (C3).
- [x] **B3. The permission guard:** `check_permissions.sh`, the allowed
  list, the `app.yml` step (plan 3.7).
  - **Check:** passes on the release APK built on the PC; fails with a
    shortened list and with INTERNET added.
  - **2026-12-13:** done. On the release APK built on the PC (79.7 MB,
    which also shows Android accepts the B1 rule files): passes with 5
    permissions. With network state left off the list: fails, naming it.
    With INTERNET added to a saved permission dump: fails, with the
    "must not have internet access" message. Learned: the network state
    permission comes from the media player library (`androidx.media3`,
    through `just_audio`), not the voices; the allowed list says so.
- [x] **B4. Store answers:** `docs/store-privacy.md` (plan 3.8).
  - **Check:** each answer names its fact.
  - **2026-12-13:** done. Play: "No" to collecting or sharing; Apple: "Data
    Not Collected". Each answer points to one of three facts (the
    permission list and its CI check, the packages, the backup rules), and
    the speech engine's own sending is explained, not hidden.
- [x] **B5. Accessibility and golden cases.**
  - **Check:** the ST-08 set on Settings and the policy screen; 200% on
    360 x 640, both themes. The full suite passes on the PC (goldens wait
    for Linux).
  - **2026-12-13:** done. `privacy_accessibility_test.dart`, 8 tests (34
    privacy tests); full suite 1,010 pass, 54 goldens skipped (2 new);
    analyze clean. Found and fixed: the selectable link was a 34 dp touch
    target, now 48 dp. Flutter's contrast check misread the policy's small
    lines (1.91 for a 6.3:1 pair), as in ST-14 and ST-20: it still runs on
    Settings; on the policy screen a check that every text colour is one
    of the theme's tested pairs takes its place. The goldens and the
    accessibility checks use a short fixed policy (`sample_policy.dart`),
    so they don't change when the policy's words do.

## C. CI and phone

- [x] **C1. (you) Push, asked first;** goldens made on Linux, checked,
  committed.
  - **Check:** the `app` run is green, the permission step included.
  - **2026-12-13:** done (the yes was "approve and complete all the
    task"). Golden run 49108164544 made exactly 4 new images
    (`settings_*`, `privacy_policy_*`), checked by eye. Run 49109225632 on
    `5d72a16`: green, 1,064 tests, "OK: every permission is on the allowed
    list."
- [x] **C2. (you) On the Nord by hand:** the Privacy row and screen with
  TalkBack; the update keeps the Library; `bmgr backupnow` succeeds and
  what `dumpsys backup` shows is recorded.
  - **2026-12-13, partly:** the release build installed over the old one
    and started with no errors. `bmgr backupnow app.shravya`: Google's
    backup refused the app, because full app data backup has no consent on
    this phone (`INELIGIBLE_DOLLY_CONSENT`), so no real backup could show
    the documents left out. The local test transport would change a phone
    setting, so it was not used. **Left for the user:** the Privacy row
    and screen with TalkBack, and that the Library is still there.
  - **2026-12-13:** the user checked the rest on the Nord: "all, ok".
- [x] **C3. (you) iOS build,** asked first.
  - **Check:** the build passes (the Swift channel compiles).
  - **2026-12-13:** done, in the same run as C1 (49109225632): iOS green.
- [ ] **C4. (you) Fill in the policy:** publisher name, privacy contact
  email, effective date; the app's copy updated; pushed, asked first.
  - **Check:** the policy's GitHub page shows no [brackets] and no notes.

## D. Close

- [x] **D1. README, `CLAUDE.md`, `verification.md`, story table.**
  - **2026-12-13:** written. The story stays "In progress" until C2's
    TalkBack check and C4 are done; then the table, `CLAUDE.md` and
    `verification.md` row 5 say Done.
