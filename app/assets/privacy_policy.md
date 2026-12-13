<!--
DRAFT for review (2026-12-13). Before publishing:
- Fill in the three [brackets]: who publishes the app, a contact email for
  privacy questions (not a personal one, if you prefer), and the date.
- This is a plain-words draft written from what the release app does. It is
  not legal advice. If the app is sold or has many users, have it checked.
- Re-check it whenever the app changes: a new permission, a new package
  that talks to the internet, accounts, or AI features. The "Facts checked"
  list at the end says what each statement rests on.
- Remove this comment block before publishing.
-->

# Shravya privacy policy

- **Effective:** [date]
- **Published by:** [developer or company name]
- **Contact:** [privacy contact email]

Shravya reads your documents aloud. This page says, in plain words, what
happens to your documents and other information when you use it.

## The short version

- **Your documents stay on your phone.** Shravya has no account, no server
  and no internet access of its own. It cannot send your documents
  anywhere.
- **We collect nothing.** No analytics, no ads, no tracking, no crash
  reports.
- **You are in control.** Delete a document in the Library, or remove the
  app, and it is gone from Shravya.

One thing outside Shravya can involve the internet: a voice marked "Needs
internet". It is explained below.

## What Shravya keeps, and where

When you import a file (PDF, Word or text) or paste text, Shravya:

- makes a private copy of it inside the app's own storage on your phone,
  so it still works if you move or delete the original;
- reads the text out of it on your phone, and keeps that text next to the
  copy;
- remembers things you choose: the title you give it, favourites, your
  place in each document, where to start, the voice, the speed, the sleep
  timer, and the app's look (light or dark).

All of this stays in the app's private storage. Other apps can't read it.

Shravya never asks for access to your files, photos, contacts, location,
microphone or camera. You choose each file yourself in your phone's file
picker, and Shravya only sees that one file. When you tap **Paste**, it
reads your clipboard once, to fill the text box.

## Reading aloud

Shravya speaks with your phone's own text-to-speech engine (on most
Android phones, Google's speech engine; on iPhone, Apple's). The text being
read is handed to that engine on your phone.

Most voices work offline. **A voice marked "Needs internet"** works
differently: the speech engine sends the text it is reading to its maker's
servers to make the sound. That is done by the speech engine, under its
maker's own privacy policy, not by Shravya. If you don't want any text to
leave your phone, choose a voice without that mark.

"Get more voices" opens your speech engine's own screen for downloading
voices. Anything you download there is between you and that engine.

## Your phone's backup

Shravya tells your phone to **leave your documents out of its backup**
(Google backup on Android, iCloud on iPhone, and moving to a new phone).
Your imported files, their text and your place in them are not backed up.

Only small settings may be backed up by your phone, such as the app's look,
the default voice and the speed. They go to your own Google or Apple
account, under their privacy policies. Shravya does not run or see these
backups.

On a new phone, Shravya starts with an empty Library, and you import your
documents again.

## Notifications and the lock screen

While Shravya reads aloud, your phone shows its playback controls and the
document's title on the lock screen and in notifications. This is done on
your phone, so you can pause or skip without opening the app.

## Deleting your information

- **One document:** in the Library, open its menu and choose Delete. Its
  copy, its text and your place in it are removed from the app.
- **Everything:** remove Shravya from your phone. All its storage goes
  with it.

Your documents are not in your phone's backup (see above), so there is
nothing to delete there.

## Children

Shravya is not made for children under 13, and it collects nothing from
anyone.

## Changes

If Shravya ever starts sending anything off your phone (for example, for
cloud voices or an account), this policy will be updated first, and the
app will tell you clearly before anything is sent.

## Contact

Questions about this policy: [privacy contact email].

<!--
Facts checked (2026-12-13, release build of commit 775de4d):
- No INTERNET permission in the merged release manifest. Permissions:
  ACCESS_NETWORK_STATE (added by a package; it only tells whether the phone
  is online), WAKE_LOCK, FOREGROUND_SERVICE, FOREGROUND_SERVICE_MEDIA_PLAYBACK.
- No analytics, ads, crash-reporting or networking package in pubspec.yaml.
- Documents are copied to the app support folder (ST-09 4.7); Delete
  removes the item's folder (ST-18 4.5).
- Backups (ST-25): Android backup rules leave out files/imports/ for cloud
  backup and device transfer (data_extraction_rules.xml, backup_rules.xml);
  iOS marks the imports folder isExcludedFromBackup at every start.
  Settings (shared_preferences) stay in the backup.
- Network voices: flutter_tts reports "needs internet" (ST-12).
- iOS: UIBackgroundModes audio only; no usage-description keys.
-->
