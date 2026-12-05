# ST-15 · Background playback, lock screen and interruptions: Plan

| | |
|---|---|
| **Spec** | [spec.md](spec.md), approved 2026-12-05 |
| **Status** | Plan approved, 2026-12-05 |
| **Next** | tasks.md (drafted) |

## 1. Approach in one paragraph

Reading stays where it is: ST-13's `readingProvider` speaks, and ST-14's
`playerActionsProvider` jumps. This story adds a **media bridge** beside
them, with no second way of speaking. The bridge watches the reading state
and tells the phone what to show (title, "section · Page X of N", playing
or paused); it turns the phone's media buttons into the same calls the
player makes. On Android, `audio_service` shows the media notification and
runs a media playback foreground service while reading, which keeps the
app alive when hidden and locked. On iOS it fills Now Playing and the lock
screen commands, and the app gets the "audio" background mode. A second
small part, the **interruption policy**, listens to `audio_session` (calls,
other apps, headphones unplugged) and decides when to pause and when to
resume. Both parts talk to the phone through small interfaces, so all the
rules are tested with fakes, without a phone.

## 2. Library choices

| Need | Choice | Why |
|---|---|---|
| Media notification, lock screen, headset buttons, staying alive | `audio_service` ^0.18.19 (MIT) | The usual Flutter package for this. Android: a `MediaSession`, the media notification and a `mediaPlayback` foreground service. iOS: Now Playing and the remote commands. It does not play sound itself, so it works with the phone's speech engine. |
| Calls, other apps, headphones unplugged | `audio_session` ^0.2.4 (MIT) | Same author; asks Android for audio focus and sets the iOS audio session, then gives interruption and "becoming noisy" events on both. |
| Speech | `flutter_tts` (as now) | No change, except the iOS audio session setting (3.6). |
| A silent sound while reading (added 2026-12-05, 3.4a) | `just_audio` ^0.10.6 (MIT) | Plays a short silent file on repeat from Shravya's own process. Uses the same `audio_session`. |

No other new packages.

## 3. Key design

### 3.1 The phone side, behind two interfaces

`lib/src/background/media_controls.dart`:

```dart
abstract class MediaControls {
  void show(MediaInfo info);        // title, second line; playing or paused
  void clear();                     // remove the notification / Now Playing
  Stream<MediaCommand> get commands;
}
enum MediaCommand { play, pause, back, forward, stop }
```

The real one wraps an `audio_service` `BaseAudioHandler`:
- `play`, `pause`, `stop` → the commands of the same name.
- `rewind` and `skipToPrevious` → `back`; `fastForward` and `skipToNext` →
  `forward` (spec Q2). A headset's one, two and three presses already
  arrive as play/pause, next and previous (`audio_service`'s `click`).
- `onTaskRemoved` (swiped away) and `onNotificationDeleted` → `stop`.
- Controls in the notification: Back 15, Play or Pause, Forward 15, Stop;
  the compact view shows the first three. `rewindInterval` and
  `fastForwardInterval` are 15 s, so iOS shows its 15-second icons.
- No duration and no seek, so no progress bar (spec 4.2).

`lib/src/background/audio_focus.dart`:

```dart
abstract class AudioFocus {
  Future<bool> take();              // before speaking
  Future<void> release();           // after stop or finish
  Stream<Interruption> get events;  // begin(kind), end(shouldResume), noisy
}
```

The real one wraps `audio_session`, set up with
`AudioSessionConfiguration.speech()` and `androidWillPauseWhenDucked:
true`, so a "duck" arrives as a pause (spec 4.5.4). Tests use fakes of both
interfaces.

### 3.2 The media bridge (spec 4.2, 4.3, 4.4, 4.6)

`mediaBridgeProvider` in `lib/src/background/media_bridge.dart`, kept alive
from the app root (`ShravyaApp` listens to it):
- Listens to `readingProvider` and the preview document.
- **Show** when reading is starting, playing, paused or failed, with the
  title and the second line; `playing` is true only while playing.
- **Clear** when reading is idle (stopped, the preview left) or finished.
- Sends the second line only when the page or section changes, not on every
  word (fewer calls to the phone).
- **Commands:** `play` → `reading.play()`; `pause` → `reading.pause()`;
  `back` and `forward` → `playerActions.tap(Jump.back / Jump.forward)` (so
  the scope edges and quick taps are ST-14's); `stop` →
  `reading.stop()`. With no document open, commands are ignored.

**The second line** is built from the strings file without a
`BuildContext` (`lookupAppLocalizations` with the phone's locale): new
strings `mediaLine` ("{section} · Page {page} of {count}") and
`mediaLinePage` ("Page {page} of {count}").

### 3.3 The interruption policy (spec 4.5, 5)

`lib/src/background/interruptions.dart`, pure logic:

| Event | When reading is | Does | Remembers "resume after" |
|---|---|---|---|
| begin (short: call, alarm, prompt) | playing | pause | yes |
| begin (for good: another app plays) | playing | pause | no (cleared) |
| begin (any) | not playing | nothing | no change |
| end, phone says resume | paused by us, and "resume after" | play | cleared |
| end, phone says do not resume | any | nothing | cleared |
| noisy (headphones out) | playing | pause | cleared |
| the user plays, pauses, stops or jumps | any | (the user's action) | cleared |

A count of open "begin" events handles two in a row: resume only when the
last one ends. If reading finished meanwhile, nothing resumes.

`audio_session` maps Android's short focus loss to begin(pause), Android's
lasting loss to begin(unknown) with no end, and iOS's begin and end (with
`shouldResume`) to the same events.

**Focus:** taken before reading starts (`take()`); released on stop and
finish. A user pause keeps it, so a quick resume needs no new request.

### 3.4 Reading in the background (spec 4.1)

- Remove `AppLifecycleListener(onHide: pause)` from `ReadingController`
  (the ST-13 Q4 stop-gap). The voice sample keeps its own "stop on hide"
  (spec 5).
- While the bridge shows "playing", `audio_service` keeps Android's
  `mediaPlayback` foreground service running. That keeps the Dart side
  alive to feed chunks with the screen locked and through Doze. On pause it
  stops being a foreground service (`androidStopForegroundOnPause: true`),
  so the paused notification can be swiped away (spec 4.6.4).
- iOS: the "audio" background mode keeps the app running while the audio
  session is active and speech is playing.

### 3.4a A silent sound while reading (added 2026-12-05, after D1)

The first D1 runs on the Nord showed that Android sends headset and media
keys to the app that last played sound itself (`Media button session is
com.brave.browser`). The phone's speech engine plays from its own app, so
Android never chose Shravya. The fix, also the one known for iOS Now
Playing (3.6, spec Q5): while reading plays, Shravya plays a one-second
silent file on repeat (`assets/audio/silence.wav`) with `just_audio`.
- It runs while reading is starting or playing, and stops on pause, stop,
  the end and a failure. Android keeps the last app that played as the
  media button app, so a headset's Play still reaches Shravya when paused.
- `just_audio` is told not to handle the audio session or interruptions
  itself: the bridge and the rules in 3.3 do that.
- Behind a small `Silence` interface (`start`, `stop`), with a fake for
  tests.

### 3.5 Android setup

- `MainActivity` extends `AudioServiceActivity` instead of `FlutterActivity`
  (the package needs it to share the Flutter engine with its service).
- `AndroidManifest.xml`: the `audio_service` service (with
  `foregroundServiceType="mediaPlayback"`) and its media button receiver;
  permissions `WAKE_LOCK`, `FOREGROUND_SERVICE` and
  `FOREGROUND_SERVICE_MEDIA_PLAYBACK`. No `POST_NOTIFICATIONS` (media
  notifications are exempt; spec 5).
- `main.dart`: `AudioService.init(...)` before `runApp`; the handler is
  given to the app through a provider override. If it fails, the app runs
  with a do-nothing `MediaControls` (and reading pauses when hidden, as
  before), so a phone quirk never stops the app from starting.

### 3.6 iOS setup

- `Info.plist`: `UIBackgroundModes` with `audio`.
- `flutter_tts`: `setSharedInstance(true)` and the `playback` category with
  `.spokenAudio` mode, so speech uses the same audio session that
  `audio_session` sets. Set once, at start.
- **Not checkable here** (spec Q5): that Now Playing shows for the speech.
  The silent sound (3.4a) is the known fix, and it runs on iOS too; that it
  works is noted in the verification as not tried on an iPhone.

### 3.7 Strings

`mediaLine`, `mediaLinePage` (3.2). The notification's button names come
from `audio_service`'s Android labels; we set them to "Back 15 seconds",
"Play", "Pause", "Forward 15 seconds" and "Stop reading" from the strings
file, so TalkBack reads the same words as in the player.

### 3.8 Folders

```
app/lib/src/background/
  media_controls.dart   interface, MediaInfo, MediaCommand, the audio_service handler
  audio_focus.dart      interface, the audio_session wrapper
  interruptions.dart    the policy (pure)
  media_bridge.dart     mediaBridgeProvider
app/test/background/    unit tests with fakes
app/integration_test/background_test.dart, app/tool/nord_background_test.sh
```

## 4. Test and check plan, mapped to the acceptance criteria

| # | Criterion | How |
|---|---|---|
| 1 | Reading goes on hidden and locked | Unit: hiding the app no longer pauses (the ST-13 test changes). Nord: `nord_background_test.sh` starts reading a long document, turns the screen off with adb, waits 30 minutes, turns it on, and reports how far reading got and the longest gap between chunks (≤ 150 ms). A second run with another app in front for 10 minutes. |
| 2 | Lock screen and notification lines and buttons | Unit (fake `MediaControls`): show and clear at each state; the line with and without sections; sent only on a page or section change; each command calls the right action. Nord: the script reads `adb shell dumpsys media_session` (title, line, state) and sends `cmd media_session dispatch` play-pause, next and previous. By hand on the Nord and Pixel: the notification and the lock screen. |
| 3 | Headphone and Bluetooth buttons | Unit: commands. Nord: the dispatched key events above. By hand: a headset or Bluetooth device. |
| 4 | Interruptions | Unit (fake `AudioFocus`): every row of 3.3, two in a row, finished meanwhile. By hand: a call from another phone, an alarm, music started in another app, headphones unplugged. |
| 5 | Ending | Unit: stop, finish and leaving the preview clear the controls; the task-removed and notification-deleted commands stop reading. By hand: swiping the app away. |
| 6 | Section 6 on Android, iOS builds | All the above; ST-13 and ST-14 tests and goldens still pass; TalkBack by hand; the iOS build in CI. |

## 5. CI

Nothing new: `app.yml` runs the tests and the Android build on Linux; the
iOS build by hand. The iOS build checks that the packages and `Info.plist`
compile; it cannot check Now Playing.

## 6. Dependencies

`audio_service` and `audio_session` added to `app/pubspec.yaml`. Native
changes: `MainActivity.kt`, `AndroidManifest.xml`, `Info.plist`.

## 7. Risks

| Risk | What we do |
|---|---|
| OnePlus phones kill background apps hard, even with a foreground service | The 30-minute locked test on the Nord is the check. If it is killed, note the phone's "battery optimisation" setting in the app's help (later), and say so in the verification. |
| iOS may not show Now Playing for synthesized speech (spec Q5) | The silent sound (3.4a) is built; that it works on an iPhone is not checkable here. |
| The silent sound uses battery | A tiny file, played only while reading; the speech engine already keeps the audio hardware on. |
| The speech engine runs in its own process: its sound may use a different audio stream than "media" | Check by hand that the volume buttons change the reading volume with the screen locked. If not, set `flutter_tts`'s audio attributes. |
| `AudioServiceActivity` changes how the app starts | The ST-08 to ST-14 phone tests run once on the Nord after the change (A task), before any other work. |
| A screen reader shares the speech engine | TalkBack hand check on the lock screen (spec 5). |
