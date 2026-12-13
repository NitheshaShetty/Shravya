# ST-25: verification against spec section 8 (task D1)

**2026-12-13.** CI: `app` run [49109225632](https://github.com/NitheshaShetty/Shravya/actions/runs/49109225632)
(commit `5d72a16`; Linux: analyze, all 1,064 tests with goldens, the release
APK and the new permission step; and the iOS simulator build).

The tests ran on the PC too: 1,010 pass (goldens are left out off Linux).

On the OnePlus Nord (Android 12), the release build was installed over
the old one and started with no errors. The TalkBack check of the Privacy
row and screen is the user's (C2). Nothing was tried on an iPhone.

| # | Criterion | Evidence | Verdict |
|---|---|---|---|
| 1 | Settings has a Privacy section with the line and a Privacy policy row (4.1) | `policy_screen_test.dart`: the label, the line, the row (48 dp, above the version), one button "Privacy policy, opens the policy" to a screen reader. Goldens `settings_*` | PASS (TalkBack on the Nord: C2) |
| 2 | The policy opens inside the app, offline, matching `docs/privacy-policy.md` (4.2) | `policy_copy_test.dart`: the app's copy equals the docs file, and the test fails on any difference. `policy_text_test.dart` (9): comments, headings, bullets, bold, the date; the real policy parses with no notes or marks. `policy_screen_test.dart`: opens above the tabs, Back returns, headings marked as headings, bold, the effective date and link at the end, the real policy opens, a load failure still shows the link. Goldens `privacy_policy_*` | PASS |
| 3 | Imported documents are left out of the cloud backup on Android and iPhone (4.3) | Android: `backup_rules_test.dart` (4): `files/imports/` left out of cloud backup, device transfer and old-style full backup, nothing else; backup stays on. The release build accepted the rule files. iPhone: `backup_exclusion_test.dart` (5): the imports folder is made and marked at every start, errors swallowed; the Swift side compiles (iOS build). See the notes for the Nord | PASS (see notes) |
| 4 | CI fails if the release app gains the internet permission or any unlisted permission (4.4) | `tool/check_permissions.sh` with `tool/allowed_permissions.txt`, a step after the release build in `app.yml`. On the PC: passes on the real APK (5 permissions); fails with a shortened list, and fails with INTERNET added, with a clear message. Green in the CI run above | PASS |
| 5 | The policy is complete and public (4.5), and the store answers are written down (4.6) | Public at the policy's GitHub page. `docs/store-privacy.md`: Play "no data collected or shared", Apple "Data Not Collected", each tied to a fact. **The publisher name, contact email and date are still placeholders (C4)** | WAITING (C4) |
| 6 | The checks in section 6 pass on Android, and the iOS build compiles | `privacy_accessibility_test.dart` (8): tap targets, labels, contrast and 200% on 360 x 640, light and dark, for Settings and the policy. All earlier tests and goldens pass. iOS build green | PASS |

**Result:** criteria 1 to 4 and 6 are met. ST-25 is done when the user
fills in the policy's three placeholders (C4) and checks the screen with
TalkBack (C2).

## Notes

- **Backup on the Nord:** `bmgr backupnow app.shravya` ran, but Google's
  backup refused the app: full app data backup has no consent on this
  phone (`INELIGIBLE_DOLLY_CONSENT`). So no real backup could show the
  documents left out. Proving it on a phone would need the local test
  backup transport, which changes a phone setting; it was not done. The
  rules are checked by tests and by the release build.
- **Network state permission:** it comes from the media player library
  (`androidx.media3`, through `just_audio`), not the voices. It only tells
  whether the phone is online and cannot send anything.
- **The link at the end** was a 34 dp touch target; it is now 48 dp
  (found by the B5 checks).
- **Contrast:** Flutter's check misread the policy's small lines (1.91 for
  a 6.3:1 pair), as in ST-14 and ST-20. It still runs on Settings; on the
  policy screen a check that every text colour is one of the theme's
  tested pairs takes its place.
- **Start-up:** `ImportStore.open` now makes the imports folder at start
  (before, the first import made it), so the iPhone mark is set each time.
- The goldens and accessibility checks use a short fixed policy
  (`app/test/privacy/sample_policy.dart`), so they don't change with the
  policy's words.
