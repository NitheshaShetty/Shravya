# ST-25 · Privacy policy and "stays on your phone": Spec

| | |
|---|---|
| **Story** | [ST-25](../../docs/story.md#st-25--privacy-policy-and-stays-on-your-phone) |
| **PRD** | 10 (Privacy and security), 9.10 (Settings: Privacy) |
| **Design** | No mockup. It uses the Settings tab's existing section style (ST-08). |
| **Depends on** | [ST-08](../ST-08-app-shell/spec.md) (Settings), the policy draft [docs/privacy-policy.md](../../docs/privacy-policy.md) |
| **Status** | Spec approved, 2026-12-13 |
| **Next** | [plan.md](plan.md) |

## 1. Why

Shravya keeps documents on the phone, and the release app has no internet
permission, so it cannot send them anywhere. That is a strong promise, but
today nothing in the app says it, and there is no privacy policy. The Play
Store and the App Store both ask for a policy link and a privacy form,
even for an app that collects nothing.

Two things can still copy text off the phone, both outside Shravya: a
voice marked "Needs internet", and the phone's own cloud backup. The
policy draft says so. This story decides what to do about the backup, and
makes sure the promise stays true as the app changes.

## 2. Scope

**In:**
- A **Privacy** section in Settings: one line saying documents stay on the
  phone, and a **Privacy policy** row (4.1).
- The policy shown **inside the app**, from a copy bundled with it, so it
  works offline and needs no internet permission (4.2, Q1).
- Imported documents **left out of the phone's cloud backup** (Android and
  iPhone); small settings stay in it (4.3, Q2).
- A **check in CI** that the release app has no internet permission, so
  the promise can't break by accident (4.4).
- The policy finished and published at a **public link** for the stores
  (4.5, Q3).
- The answers for the Play Store "Data safety" form and Apple's "App
  Privacy" written down (4.6).

**Out:**
- Accounts, server data and deleting an account: they return with ST-22
  (story index note, 2026-12-13).
- Onboarding screens (backlog). The Settings line is enough for now.
- Changing how "Needs internet" voices work. They keep their tag (ST-12);
  the policy explains it.
- Translating the policy. English first, like the rest of the app.

## 3. Terms

- **Cloud backup:** the phone's own copy of app data in the user's Google
  or iCloud account, made by the phone, not by Shravya.
- **Internet permission:** what an Android app must declare to use the
  internet. Shravya's release build doesn't declare it.
- **Data safety / App Privacy:** the forms in the Play Console and App
  Store Connect where an app says what data it collects.

## 4. Requirements

### 4.1 The Privacy section in Settings

1. Below Appearance and above the version line: a section **Privacy**.
2. One line: **"Your documents stay on this phone. Shravya has no account
   and sends nothing."**
3. A row **Privacy policy**, full width, at least 48 dp high, that opens
   the policy screen (4.2).
4. To a screen reader, the row reads "Privacy policy, opens the policy".

### 4.2 The policy screen

1. A screen above the tabs with a back arrow and the title **Privacy
   policy**. Back returns to Settings.
2. It shows the policy text: headings, paragraphs, bullet lists and bold
   words, in the app's text styles, both themes. The draft's notes for the
   author (the hidden comment blocks) are not shown.
3. The text comes from a copy bundled in the app. `docs/privacy-policy.md`
   stays the one source: a test fails if the app's copy differs from it.
4. Long text scrolls; 200% text wraps and nothing is cut off. Headings are
   headings to a screen reader.
5. At the end: "Effective [date]" from the policy, and the public link
   (4.5) as plain text that can be selected and copied. It is not a
   tappable link: opening a browser is not needed to read the policy.

### 4.3 Documents out of the cloud backup (Q2)

1. **Android:** the imports folder (each document's copy, its text, and
   the place and choices kept with it) is excluded from Auto Backup and
   from phone-to-phone transfer. Small settings (theme, default voice,
   speed, Library sort) stay in the backup.
2. **iPhone:** the imports folder is marked "do not back up", so iCloud
   and computer backups leave it out. Settings stay in.
3. After a restore to a new phone, Shravya starts with an empty Library
   and the old settings. No error is shown (ST-18 already leaves out items
   whose files are missing).
4. The policy's backup paragraph changes to match: documents are not in
   the backup; only small settings may be.

### 4.4 Keeping the promise (CI)

1. After the release APK is built in CI, a step reads its permissions and
   **fails if `android.permission.INTERNET` is in the list**.
2. It also fails if a permission is added that is not on an allowed list
   (today: network state, wake lock, foreground service, media playback
   service, and the app's own receiver permission), so any new permission
   is a conscious choice that the policy must reflect.
3. The step's message says to update the policy and the store forms when
   the list changes.

### 4.5 The published policy (Q3)

1. The three placeholders are filled in by you: publisher name, privacy
   contact email, effective date. No personal data goes in that you don't
   choose to publish.
2. Published at a public link the stores accept. The repo is public, so
   the link is the GitHub page of `docs/privacy-policy.md` (Q3).
3. The draft notes at the top are removed, or kept hidden in comments.
   The "Facts checked" notes stay hidden, for the next review.

### 4.6 Store answers

1. `docs/store-privacy.md` lists the answers for the Play Store "Data
   safety" form (no data collected, no data shared, no encryption in
   transit needed because nothing is sent, deletion by Delete or removing
   the app) and Apple's "App Privacy" ("Data Not Collected").
2. Each answer names the fact it rests on (4.4's permission list, the
   packages, 4.3).

## 5. Edge cases

- **Policy text with a heading level the screen doesn't know:** shown as
  a heading of the nearest level; a test covers every element the policy
  uses.
- **An old backup already holds documents** (made before this story): a
  restore may bring them back. They are listed as normal, since they are
  the user's own. The exclusion applies to backups made from now on.
- **iPhone, the folder is created after start:** it is marked when it is
  made, and again at start in case it already exists.
- **A user picks a "Needs internet" voice:** nothing changes here; the
  tag and the policy cover it.
- **Large text (200%) on a small screen:** the Privacy line, the row and
  the policy screen wrap and are not cut off.

## 6. Checks and thresholds

| Measure | Threshold |
|---|---|
| Settings (widget tests): the Privacy section, the line, the row opens the policy | As 4.1 |
| Policy screen (widget tests): headings, paragraphs, bullets, bold; comments hidden; effective date and link at the end | As 4.2 |
| The app's copy matches `docs/privacy-policy.md` (test) | Exactly |
| Android backup rules (test on the manifest and rules files): the imports folder excluded for Auto Backup and transfer, settings kept | As 4.3.1 |
| iPhone: the imports folder marked "do not back up" (unit test of the call; the iOS build compiles) | As 4.3.2 |
| Restore with no documents: empty Library, settings kept, no error (test) | As 4.3.3 |
| CI permission check: passes now; fails on a test branch that adds INTERNET (proved once, then removed) | As 4.4 |
| Accessibility (ST-08 set), both themes, 200% on 360 x 640 | Pass on Settings and the policy screen |
| Goldens | Settings with the Privacy section; the top of the policy screen; light and dark |
| On the Nord, by hand | The Privacy row and screen, TalkBack; `adb shell bmgr` backup test shows no imports folder |
| ST-08 to ST-20 and ST-26 tests and goldens | Still pass |

## 7. Errors

None shown. If the bundled policy can't be read (it always ships with the
app), the screen shows the public link instead.

## 8. Acceptance criteria

1. Settings has a Privacy section with the "stays on this phone" line and
   a Privacy policy row (4.1).
2. The policy opens inside the app, offline, matching
   `docs/privacy-policy.md` (4.2).
3. Imported documents are left out of the phone's cloud backup on Android
   and iPhone (4.3).
4. CI fails if the release app gains the internet permission or any
   permission not on the list (4.4).
5. The policy is complete and at a public link (4.5), and the store
   answers are written down (4.6).
6. The checks in section 6 pass on Android, and the iOS build compiles.

## 9. Open questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | Show the policy inside the app, or open it in the browser? | **Inside the app.** It works offline, needs no new package and no internet, and fits the "nothing leaves the phone" promise. A small renderer for the few Markdown pieces the policy uses (headings, paragraphs, bullets, bold) is enough; a Markdown package would be more than needed. |
| Q2 | Leave imported documents out of the cloud backup? | **Yes.** Then "your documents stay on this phone" is true without a footnote. The cost: a new phone starts with an empty Library, and documents are imported again. Small settings stay in the backup, so the app still feels familiar. The iPhone part needs a few lines of native code, checked only by the iOS build in CI (no Mac here). |
| Q3 | Where to publish the policy? | **The GitHub page of `docs/privacy-policy.md`.** The repo is public, it costs nothing, and GitHub hides the comment notes. A nicer address (GitHub Pages or a domain) can come later without changing the app, since the app shows its own copy. |
| Q4 | Who publishes the app, and which contact email? | **Yours to decide** (4.5.1). A separate address for privacy questions keeps your personal email out of a public page. |
