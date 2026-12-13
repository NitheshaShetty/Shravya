# ST-28 · The store release (version 1.0 on Google Play): Spec

| | |
|---|---|
| **Status** | Draft, paused 2026-12-13: comes after ST-27 (the tested first version). Not approved |
| **Depends on** | ST-27 |
| **Phase** | 1 |

## 1. Why

Every Phase 1 story is done or almost done (ST-25 waits only on the
policy's name, email and date). The app does the core job from the PRD
(section 19): **pick a document, read it, choose a voice, listen, resume
later.** It is time to put it in people's hands.

A store release needs more than a working app: a signing key, a store
account, a listing, a round of testing on real phones, and Google's own
test period for new accounts. This story plans all of it, and says who
does each step.

## 2. Scope

**In:**
- Android only, on Google Play, free, no ads, no in-app purchases (Q1, Q8).
- Version **1.0.0** (Q3).
- What the app still lacks for a store: a release signing key, the
  open-source licences screen, the policy's three blanks.
- A release-candidate test on the Nord and the Pixel 10a.
- The store listing, the Play forms, Google's test tracks, a staged
  rollout.
- A GitHub release `v1.0.0` (asked first, as always).

**Out (later):**
- **iPhone.** It has never run on a real iPhone, and an App Store release
  needs a paid Apple account ($99 a year) and signing in CI (there is no
  Mac here). Suggested as version 1.1, its own story (Q1).
- Accounts, sync, usage limits (ST-21 to ST-24): they come with the first
  AI feature, as decided on 2026-12-13.
- Crash reporting inside the app: it would break "sends nothing". Google
  Play's own Android vitals show crashes from people who allow it, with no
  code in the app.

## 3. Terms

- **Upload key:** the key that signs what is uploaded to Play. Google
  keeps the real app signing key ("Play App Signing"). If the upload key
  is lost, Google can reset it; the app is not lost.
- **AAB:** the file uploaded to Play (an app bundle). Play makes a small
  download for each phone from it.
- **Internal test / closed test / production:** Play's tracks. Internal
  is up to 100 testers, at once, no review. Closed is a named group,
  reviewed. Production is everyone.

## 4. What has to happen

### 4.1 Finish the app (Claude)

1. **ST-25 C4:** fill in the publisher name, privacy contact email and
   effective date in both copies of the policy (needs Q2's answers).
2. **Open-source licences:** a "Open-source licences" row in Settings,
   opening Flutter's licence page. The fonts' licences are already
   registered (`theme/fonts.dart`); check that PDFium's licence (BSD)
   shows too, and add it if not. The fonts' licence (OFL) and PDFium's
   require the notice to ship with the app.
3. **Version** `1.0.0+1` in `pubspec.yaml`. Each upload to Play needs a
   higher build number: +2, +3, and so on.
4. **Release signing:** `build.gradle.kts` reads `android/key.properties`
   when it exists and signs with the upload key; without it (CI, other
   PCs) it keeps the debug key, so CI still builds. `key.properties` and
   the key file are already ignored by git: they must never be pushed
   (public repo).
5. **Build the AAB on this PC** (`flutter build appbundle --release`),
   so the key never leaves it (Q5). The permission check (ST-25) also runs
   on the AAB.
6. **PRD section 13** updated: login, secure storage and usage limits
   move from "MVP Must" to "with the first AI feature", as decided.

### 4.2 Accounts and keys (you)

1. **Play Console developer account:** a one-time $25 fee and an identity
   check by Google, which can take a few days. Personal or organisation
   (Q2). Start this first: it is the slowest step you control.
2. **Name check:** search Play for "Shravya", and check the trademark
   databases if you want certainty (the PRD asks for this before launch).
3. **The package name `app.shravya` is permanent** once published. Confirm
   it (Q6).
4. **Create the upload key** with `keytool` on this PC. It asks for a
   password: you type it, not Claude. Keep a copy of the key file and the
   password somewhere safe, outside the repo (a password manager and a USB
   stick, for example).

### 4.3 The release-candidate test (Claude writes the list, you and Claude check)

A written checklist (`checklist.md`) covering each story's main paths,
run on the signed release build:

- **On the Nord and the Pixel 10a** (the Pixel has never been checked).
- **A fresh install** and **an update over the current build**, so the
  Library and the saved place survive the update.
- Real documents: a long PDF, a Word file, a text file, a scanned PDF (it
  must say it has no text), a locked PDF.
- Listening with the screen locked, headphones, a phone call in the
  middle, the sleep timer.
- TalkBack, 200% text, dark theme, very little free space.
- The phone tests in `app/tool/` that can run (Claude, over adb).

Anything that fails is fixed and the list is run again on the fixed
build.

### 4.4 The store listing and Play forms (Claude drafts, you enter them)

Claude drafts these in `specs/ST-28-store-release/listing.md`; you paste
them into the Play Console (Claude does not sign in to your account):

- **App name** (30 characters), **short description** (80) and **full
  description** (4,000), plain words, English (Q7).
- **App icon** 512 x 512 (from `assets/icon/`) and a **feature graphic**
  1024 x 500.
- **Phone screenshots** (2 to 8), taken on the Nord with public-domain
  documents only, never personal files.
- **Data safety:** from `docs/store-privacy.md` ("no data collected or
  shared").
- **Privacy policy URL:** the policy's GitHub page.
- **Content rating** questionnaire: no violence, no user content, no
  sharing.
- **Target audience:** 13 and over, so the app is not under the Families
  rules (Q9).
- **Ads:** none. **App access:** no login needed.
- **Countries** (Q7) and **price: free** (Q8).

### 4.5 Google's test tracks (you, with Claude's help)

1. **Internal test:** upload the AAB, install it from Play on the Nord and
   the Pixel. This checks the real Play download (Play signs it with its
   own key) before anyone else sees it.
2. **Closed test:** Google requires new personal accounts to run a closed
   test with **at least 12 testers for 14 days in a row** before
   production can be requested (check the current rule in the Play Console
   when the account is made). Testers join by a link with a Google
   account. Feedback goes to an email address or a form (Q4).
3. **Production:** apply for production access, answer Google's
   questions about the test, then submit. Review usually takes a few days.
4. **Staged rollout:** 20% of new installs first, watch Android vitals
   (crashes, "app not responding") for 2 or 3 days, then 100%.

### 4.6 Release on GitHub (Claude, asked first)

Tag `v1.0.0` on the released commit, a GitHub release with short release
notes (no APK attached: the store is the download). Cancel the duplicate
CI runs the tag starts (`CLAUDE.md`, CI quirks). `CLAUDE.md` and the
story table record the release.

## 5. Order and time

| Week | Claude | You |
|---|---|---|
| 1 | 4.1 (licences, version, signing set-up, PRD), checklist, listing drafts, screenshots | Play account and identity check, name check, Q answers, upload key |
| 1 to 2 | Build the signed AAB; release-candidate test with you; fixes | Internal test from Play; find 12 testers |
| 2 to 4 | Fixes from testers, new builds (+2, +3) | Closed test runs 14 days |
| 4 to 5 | GitHub release, notes | Production request, review, staged rollout |

About **4 to 5 weeks**, most of it Google's 14-day test and reviews. With
an organisation account, or if the 14-day rule doesn't apply to your
account, it is about 2 weeks shorter.

## 6. Checks

- The signed AAB's permissions pass `check_permissions.sh` (no internet).
- The checklist passes on both phones, on the build that goes to Play.
- The build installed from Play's internal test works like the local one.
- An update over the old build keeps the Library and places.
- The listing's claims match the app and the policy (no "AI", no
  "natural voices": the voices are the phone's own).
- Nothing secret is pushed: `git ls-files` shows no key, no
  `key.properties`.

## 7. Risks

| Risk | What we do |
|---|---|
| Identity check or production review is slow or asks for changes | Start the account first; keep the listing plain and accurate |
| Fewer than 12 testers | Friends, family, colleagues; a short message Claude drafts (you send it) |
| The upload key is lost | Keep two copies; Play App Signing lets Google reset the upload key |
| A phone with no good voice for a language | ST-26 already sends people to the engine's downloads; the listing says voices come from the phone |
| A crash only on some phones | Staged rollout and Android vitals; a fix goes out as 1.0.1 |
| The repo is public | Signing files are ignored by git; checked before each push |

## 8. Acceptance criteria

1. Version 1.0.0 is live on Google Play in the chosen countries, at 100%.
2. It is signed with the upload key, under Play App Signing, and the key
   is kept in two safe places, not in the repo.
3. The policy has no blanks, and the app shows open-source licences.
4. The checklist passed on the Nord and the Pixel 10a with the released
   build.
5. The Play forms match `docs/store-privacy.md` and the policy.
6. `v1.0.0` is tagged on GitHub with release notes.

## 9. Open questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | Android only for 1.0, iPhone in 1.1? | **Yes.** iPhone has never been tried on a real phone, needs a paid Apple account and CI signing. Android first gets real users sooner. |
| Q2 | Play account: personal or organisation? Publisher name and contact email (also fills ST-25 C4)? | **Yours.** Personal is quicker to set up but has the 12-tester rule and shows your name. Organisation needs a D-U-N-S number. Use a separate email for the store and privacy questions (for example a new Gmail), not your personal one: both are public. |
| Q3 | Version 1.0.0, or 0.9 as an "early access" version? | **1.0.0.** The core job is complete and tested. |
| Q4 | Who are the 12+ testers, and where does feedback go? | A list of friends and family with Android phones; feedback to the store contact email. |
| Q5 | Build the signed AAB on this PC, or in CI with the key as a secret? | **This PC.** The key never leaves it. CI signing can come later if releases get frequent. |
| Q6 | Keep the package name `app.shravya`? | **Yes.** It is clean and already used everywhere; it can never change after release. |
| Q7 | Which countries, and the listing in English only? | **All countries, English listing.** The app is free and costs nothing to run per user; Indian languages work where the phone has the voice. |
| Q8 | Free, no ads? | **Yes.** On Play a free app can never later become paid, but it can add in-app purchases later (for AI features). |
| Q9 | Target audience? | **13 and over.** Under-13 brings the Families rules and more forms, for no gain now. |
