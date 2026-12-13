# ST-25 · Privacy policy and "stays on your phone": Plan

| | |
|---|---|
| **Spec** | [spec.md](spec.md), approved 2026-12-13 |
| **Status** | Draft, 2026-12-13 |
| **Next** | tasks.md, after this plan is approved |

## 1. Approach in one paragraph

The policy stays one Markdown file, `docs/privacy-policy.md`. The app
ships a copy as an asset, and a test keeps the two the same. A small
renderer turns the few Markdown pieces the policy uses into the app's text
styles, on a new screen opened from a new Privacy section in Settings. The
documents are kept out of backups by Android backup rules (two small XML
files) and, on iPhone, by marking the imports folder "do not back up"
through a tiny native call. A script in CI reads the release APK's
permissions and fails on anything not on an allowed list. No new packages.

## 2. Packages

None new. Android's `aapt` (already on the CI runner) reads the APK's
permissions.

## 3. Key design

### 3.1 The policy file and the app's copy

- `docs/privacy-policy.md` stays the source. Two changes first:
  - The **Effective / Published by / Contact** lines become a short
    bullet list, so they show on separate lines (in Markdown, lines
    next to each other join into one paragraph, on GitHub too).
  - The backup paragraph changes to spec 4.3.4: documents are left out;
    only small settings may be backed up.
- The copy: `app/assets/privacy_policy.md`, listed in `pubspec.yaml`.
- `test/privacy/policy_copy_test.dart` compares the two files, with line
  endings made the same first (Windows and Linux). If it fails, the
  message says to copy the file again.

### 3.2 The renderer (`lib/src/privacy/policy_text.dart`, new)

- `parsePolicy(String md) -> List<PolicyBlock>`, pure Dart:
  - removes `<!-- ... -->` comments, over several lines too;
  - `#`, `##`, `###` lines become headings (level 1 to 3);
  - lines starting `- ` become bullets; indented lines after them join
    the bullet;
  - other lines join into paragraphs, split at blank lines;
  - inside any text, `**bold**` becomes bold spans. Nothing else is
    supported, and a test lists every element the policy uses.
- `PolicyBlock` is a small sealed type: `Heading(level, spans)`,
  `Paragraph(spans)`, `Bullet(spans)`.
- The effective date for the screen's end line is read from the
  "Effective" bullet (`policyEffective(md)`), or left out if missing.

### 3.3 The policy screen (`lib/src/privacy/policy_screen.dart`, new)

- Route `Routes.privacyPolicy = '/settings/privacy'`, a child of the
  Settings route with `parentNavigatorKey: root`, so it covers the tabs,
  as the player does. Back returns to Settings.
- `Scaffold` with an `AppBar` titled "Privacy policy" and a scrolling
  list of the blocks:
  - the level-1 heading is left out (the app bar says it);
  - level 2 uses `titleMedium`, level 3 `titleSmall`, both marked as
    headings for screen readers;
  - paragraphs and bullets use `bodyLarge`; bullets have a "•" and a
    hanging indent.
- The asset is loaded with `rootBundle.loadString` through a provider,
  so tests can give their own text. If loading fails, the screen shows
  the public link only (spec 7).
- At the end: "Effective {date}" and the public link in a `SelectableText`.
  The link is a constant, `privacyPolicyUrl`, the GitHub page of
  `docs/privacy-policy.md`.

### 3.4 Settings (`settings_screen.dart`)

- A new section between Appearance and the version line:
  `SectionLabel("Privacy")`, the line, and a full-width row "Privacy
  policy" with a chevron, at least 48 dp high (`ShravyaSize.minTouch`).
- The row's semantics label: "Privacy policy, opens the policy".

### 3.5 Android backups

- Getting the folder right: `path_provider` puts the app support folder
  in Android's files folder, so the imports live at
  `files/imports/`. Settings (`shared_preferences`) live in the
  `sharedpref` area and are not touched.
- `android/app/src/main/res/xml/data_extraction_rules.xml` (Android 12
  and later): `<cloud-backup>` and `<device-transfer>`, each with
  `<exclude domain="file" path="imports/"/>`.
- `android/app/src/main/res/xml/backup_rules.xml` (Android 11 and
  earlier): `<full-backup-content>` with the same exclude.
- The manifest's `<application>` gets
  `android:dataExtractionRules="@xml/data_extraction_rules"` and
  `android:fullBackupContent="@xml/backup_rules"`. `allowBackup` stays
  on, so settings are backed up.
- `test/privacy/backup_rules_test.dart` reads the manifest and both XML
  files and checks: both attributes set, `imports/` excluded in all three
  places, nothing else excluded (so settings stay).

### 3.6 iPhone backups

- `ios/Runner/AppDelegate.swift`: in `didInitializeImplicitFlutterEngine`,
  a method channel `app.shravya/backup` with one method,
  `excludeFromBackup(path)`, which sets `isExcludedFromBackup = true` on
  the folder's URL. About 15 lines of Swift.
- Dart: `BackupExclusion` (`lib/src/privacy/backup_exclusion.dart`) with
  one method, `exclude(Directory)`. On iOS it calls the channel; on
  Android it does nothing (the XML rules cover it). Errors are caught and
  ignored: a failed mark must never stop the app.
- `ImportStore.open()` calls it on the imports folder at every start,
  after creating the folder if needed (spec 5: marked when made, and
  again at start).
- Test: a fake channel records the call with the imports path, on iOS
  only, and an error from it is swallowed. The Swift is checked by the
  iOS build in CI (no Mac here).

### 3.7 The permission check in CI

- `app/tool/check_permissions.sh <apk> <allowed-list>`: runs `aapt dump
  permissions`, compares the names with `app/tool/allowed_permissions.txt`
  (one per line, with a comment each), and fails on anything extra. Any
  extra name, and above all `android.permission.INTERNET`, is printed with
  "Update docs/privacy-policy.md and docs/store-privacy.md, then the
  allowed list."
- `app.yml` runs it right after `flutter build apk --release`.
- Proving it fails (spec 6): instead of a throw-away branch, the script
  is run once locally on the release APK with a shortened allowed list,
  and once with `INTERNET` added to a copy of the APK's list in a test.
  This proves the same thing without an extra CI run. A small Dart test
  covers the comparison logic too, if the script grows beyond a few
  lines.

### 3.8 Store answers (`docs/store-privacy.md`, new)

- Play "Data safety": no data collected; no data shared; the security
  section's questions marked not applicable because nothing is sent;
  deletion: Delete in the Library, or remove the app.
- Apple "App Privacy": Data Not Collected.
- Each answer cites its fact: the allowed permission list (3.7), the
  package list, and the backup rules (3.5, 3.6).

### 3.9 Strings (`lib/l10n/app_en.arb`)

New: `privacySection` ("Privacy"), `privacyLine` (spec 4.1.2),
`privacyPolicyRow` ("Privacy policy"), `privacyPolicyRowHint` (the
screen reader label), `privacyPolicyTitle` ("Privacy policy"),
`privacyEffective` ("Effective {date}"), `privacyLinkLabel` ("Also at:").

## 4. Files touched

| File | Change |
|---|---|
| `docs/privacy-policy.md` | Header as a list; backup paragraph (3.1) |
| `app/assets/privacy_policy.md`, `pubspec.yaml` | The app's copy (3.1) |
| `lib/src/privacy/policy_text.dart` | New: the parser (3.2) |
| `lib/src/privacy/policy_screen.dart` | New: the screen (3.3) |
| `lib/src/privacy/backup_exclusion.dart` | New: the iPhone mark (3.6) |
| `lib/src/router.dart` | The policy route |
| `lib/src/settings/settings_screen.dart` | The Privacy section (3.4) |
| `lib/src/import/import_store.dart` | Marks the imports folder at start |
| `android/app/src/main/AndroidManifest.xml`, `res/xml/*.xml` | Backup rules (3.5) |
| `ios/Runner/AppDelegate.swift` | The channel (3.6) |
| `app/tool/check_permissions.sh`, `app/tool/allowed_permissions.txt`, `.github/workflows/app.yml` | The permission check (3.7) |
| `docs/store-privacy.md` | New: store answers (3.8) |
| `lib/l10n/app_en.arb` and the generated files | Strings (3.9) |
| `test/privacy/*`, `test/goldens` | Tests and goldens (5) |

## 5. Tests

| Test | What it checks |
|---|---|
| `policy_copy_test.dart` | The app's copy equals `docs/privacy-policy.md` |
| `policy_text_test.dart` (unit) | Comments removed (one and several lines); headings 1 to 3; bullets with joined lines; paragraphs joined and split; bold spans; the effective date; the real policy parses with no unknown pieces |
| `policy_screen_test.dart` (widget) | Title, headings marked as headings, bullets, bold; no comment text; the end lines; a load failure shows the link; Back to Settings |
| `settings_screen_test.dart` (widget) | The Privacy section, the line, the row opens the policy |
| `backup_rules_test.dart` | 3.5's checks on the manifest and both XML files |
| `backup_exclusion_test.dart` | iOS calls the channel with the imports path; Android doesn't; errors are swallowed; `ImportStore.open` calls it |
| Accessibility (ST-08 set) | Settings and the policy screen, both themes, 200% on 360 x 640 |
| Goldens (Linux CI) | `settings_{light,dark}` (changes), `privacy_policy_{light,dark}` (new) |
| CI permission check | Green on the real APK; shown to fail on a shortened list and with INTERNET added (3.7) |
| On the Nord, by hand | The row and screen with TalkBack; the app still starts and keeps its Library after the update; a backup check with `adb shell bmgr` as far as the phone allows (6) |

## 6. Risks

| Risk | What we do |
|---|---|
| The Nord can't show what a backup holds without root | The XML tests are the main proof. On the phone, `bmgr backupnow app.shravya` must still succeed (the rules are valid), and `dumpsys backup` is recorded. The verification says plainly what was and wasn't seen. |
| The Swift channel can't be tried here | The iOS build compiles it in CI; the Dart side swallows errors, so a mistake can't stop the app. Noted as "iOS built, not tried" as in other stories. |
| The policy and the app's copy drift | The copy test fails; the fix is one copy command. |
| A package update adds a permission | The CI check fails with the message to update the policy (3.7). |
| The `aapt` path differs on the runner | The script finds the newest build-tools folder under `$ANDROID_HOME` itself. |
| Settings goldens change | Updated on Linux CI, as before. |
