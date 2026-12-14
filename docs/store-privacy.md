# Store privacy answers

The answers for the Play Console "Data safety" form and App Store Connect
"App Privacy", for the release app as it is now (ST-25, 2026-12-13; voice packs added
2026-12-14, ST-29). They
must match the [privacy policy](privacy-policy.md). Check them again
whenever the permission guard (`app/tool/allowed_permissions.txt`) or the
policy changes.

## Google Play: Data safety

| Question | Answer | Why |
|---|---|---|
| Does your app collect or share any of the required user data types? | **No** | The app goes online only to download voice pack files the user asks for (fact 1); no user data is in those requests, and there is no analytics, ads or crash-reporting package (fact 2). |
| Is all of the user data collected by your app encrypted in transit? | Not asked when the answer above is No | No user data is sent. The downloads use HTTPS (fact 1). |
| Do you provide a way for users to request that their data is deleted? | Not asked when nothing is collected | Users delete a document in the Library, or remove the app (policy, "Deleting your information"). |
| Privacy policy link | The policy's GitHub page | `privacyPolicyUrl` in `app/lib/src/privacy/policy_screen.dart` |

Notes for the form:
- Voice pack downloads: a plain HTTPS download from GitHub releases. The
  request carries no identifier, account or document text. GitHub, like any
  web host, sees the internet address; that is GitHub's processing as the
  host, not data Shravya collects. Check this reading against Play's
  current guidance when filling in the form.
- The text read aloud goes to the phone's own speech engine, another app
  on the phone. With a voice marked "Needs internet", that engine may send
  the text to its maker. That is the engine's collection, not Shravya's;
  the policy explains it.
- Files the user picks are copied into the app's private storage on the
  phone and left out of backups (fact 3). Data kept only on the device is
  not "collected" in Play's sense.

## Apple: App Privacy

| Question | Answer | Why |
|---|---|---|
| Do you or your third-party partners collect data from this app? | **No: "Data Not Collected"** | Same as above: the only network use downloads voice pack files and sends no user data (fact 1); no tracking code (fact 2); documents stay on the phone and out of iCloud backup (fact 3). |
| Tracking (App Tracking Transparency) | Not used | No tracking or advertising code (fact 2). |
| Privacy policy URL | The policy's GitHub page | As above |

The iOS app has no permission prompts: `Info.plist` has no usage
descriptions, only background audio.

## The facts these rest on

1. **Permissions and network:** the release APK asks for internet (only
   to download voice packs, ST-29), wake lock, foreground service, media
   playback service, network state (from the media player library) and the
   app's own receiver guard. CI checks this list on every build
   (`app/tool/check_permissions.sh`, ST-25 B3). Only
   `app/lib/src/natural/downloader.dart` opens connections (a test checks
   this); it fetches the files listed in `catalog.dart` from this
   repository's `voices-1` release.
2. **Packages:** `app/pubspec.yaml` has no analytics, ads, crash-reporting,
   account or networking package.
3. **Backups:** Android backup rules leave out `files/imports/` and
   `files/voices/` (`app/android/app/src/main/res/xml/`); on iPhone both
   folders are marked "do not back up" at every start (ST-25 B1, B2;
   ST-29 B3). Only small settings may be backed up.

If any of these change (a new permission, a package that talks to the
internet, accounts or AI features), update the policy and both forms in
the same change.
