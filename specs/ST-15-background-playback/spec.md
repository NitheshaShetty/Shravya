# ST-15 · Background playback, lock screen and interruptions: Spec

| | |
|---|---|
| **Story** | [ST-15](../../docs/story.md#st-15--background-playback-lock-screen-and-interruptions) |
| **PRD** | 8.5 (background, screen locked, interruptions, headphone and Bluetooth controls), 8.7 (stop from the notification; "Chapter 3: Pricing, Page 42 of 120" on the lock screen) |
| **Design** | No mockup: the lock screen and notification are drawn by the phone. |
| **Depends on** | [ST-13](../ST-13-tts-playback/spec.md) (reading, the position, pause and resume), [ST-14](../ST-14-player-screen/spec.md) (Back and Forward 15, the player) |
| **Used by** | ST-17 (saving the position: reading now goes on while the app is hidden), ST-19 (the sleep timer runs with the screen locked) |
| **Status** | Spec approved, 2026-12-05 |
| **Next** | plan.md (drafted) |

## 1. Why

People listen to long documents while walking, driving or cooking. Today
Shravya pauses as soon as the screen locks or the user opens another app
(ST-13 Q4). That makes it a reading app, not a listening one. This story
lets reading go on in the background and with the screen locked. It also
puts the controls where the user already looks for them: the lock screen,
the notification, and the buttons on headphones. And it behaves well when
a call comes in or another app starts to play.

## 2. Scope

**In:**
- **Background and locked screen:** reading goes on when the app is hidden
  or the screen is locked, on Android and iOS, until the scope ends or the
  user stops it.
- **Media controls on the lock screen and in the notification:** the
  document title, the section and the page; Play / Pause, Back 15 and
  Forward 15; and Stop.
- **Headphone and Bluetooth buttons:** play, pause, and the next and
  previous buttons.
- **Interruptions:** calls, alarms, other apps playing sound, and
  headphones being unplugged.

**Out (later stories):**
- Saving the position when the app is closed, and resuming after a restart
  (ST-17). In ST-15, swiping the app away stops reading (4.6).
- A sleep timer (ST-19).
- A small player on the other tabs. Leaving the preview inside the app
  still stops reading, as in ST-13 (Q6).
- Dragging to seek on the lock screen (no seek, as in ST-14 Q4).
- Speed and voice on the lock screen: they stay in the app.
- Car screens (Android Auto, CarPlay). A car's Bluetooth buttons work like
  any headset's.
- Notifications about other things (PRD 8.13).

## 3. Terms

- **Hidden:** the app is not on screen: another app is open, the home
  screen shows, or the screen is locked.
- **Media controls:** the controls the phone draws for the app that is
  playing: the media notification and the lock screen on Android, and the
  lock screen and Control Centre on iOS ("Now Playing").
- **Interruption:** something else needs the sound for a while (a call, an
  alarm, a navigation prompt) or for good (another app starts music).

## 4. Requirements

### 4.1 Reading goes on when hidden

1. When the app is hidden while reading, reading goes on. It no longer
   pauses (this undoes ST-13 Q4).
2. It goes on for as long as there is text to read in the scope: an hour
   with the screen locked is normal. The phone's battery saving must not
   stop it.
3. Chunks are fed as in ST-13, with no longer gaps than when the app is on
   screen.
4. When the user comes back, the app shows where reading is now: the
   player or the preview, as they left it.
5. When reading is paused, stopped or finished, the app may be put to sleep
   by the phone as usual.

### 4.2 What the media controls show

1. **Title line:** the document title.
2. **Second line:** the section and the page, as PRD 8.7 says:
   "2. Market · Page 3 of 12". With no sections: "Page 3 of 12".
3. **Picture:** the app icon.
4. The lines change as reading moves to a new page or section.
5. No progress bar and no time: Shravya does not know the length of the
   speech (ST-14 Q1).

### 4.3 The media buttons

1. **Play / Pause:** as the player's button (ST-13 pause and resume:
   resume says the sentence again).
2. **Back 15 and Forward 15:** as the player's buttons (ST-14 4.7),
   including the scope edges and quick taps.
3. **Stop:** as "Stop reading" in the player (back to the scope's start).
   On Android it is a button in the notification. On iOS, the lock screen
   has no Stop button, so Pause is the way to stop (Q4).
4. When reading finishes, the media controls go away (Q4).

### 4.4 Headphone and Bluetooth buttons

1. **Play / pause button** (one press on most headsets): play or pause.
2. **Next and previous** (two and three presses, or the arrow buttons on a
   car or headphones): Forward 15 and Back 15 (Q2).
3. These work with the app hidden and with the screen locked, and also
   when the app is on screen.

### 4.5 Interruptions

1. **A call, an alarm, or another short sound that needs the speaker**
   (navigation prompt, voice assistant): reading pauses. When it ends,
   reading resumes on its own if it was playing before, saying the
   sentence again (Q3). If the user paused or stopped it meanwhile, it
   stays that way.
2. **Another app starts playing for good** (music, a video, a podcast):
   reading pauses and does not resume on its own.
3. **Headphones unplugged or Bluetooth disconnected:** reading pauses, so
   the phone does not start speaking out loud. It does not resume on its
   own.
4. Shravya never lowers its volume to play under another sound: spoken
   text under other speech cannot be followed, so it pauses instead.
5. A ST-12 voice sample in Voices follows the same rules.

### 4.6 Ending

1. **Stop** (in the app or in the media controls) and **finishing** remove
   the media controls.
2. **Swiping the app away** from the recent apps on Android stops reading
   and removes the notification.
3. **Leaving the preview inside the app** (Back, another tab) stops
   reading, as in ST-13.
4. **Paused for a long time:** the media controls stay, so the user can
   resume from the lock screen. On Android the user may swipe the paused
   notification away, which stops reading.

## 5. Edge cases

- **TalkBack or VoiceOver on:** the screen reader speaks with the same
  engine. Reading must go on, and the screen reader must still be heard on
  the lock screen.
- **A call while paused:** stays paused after the call.
- **Two interruptions in a row** (an alarm during a call): resumes only
  after the last one ends.
- **Interruption at the end of the scope:** the end still finishes, with no
  resume after.
- **Headphones plugged in:** nothing starts on its own.
- **Bluetooth headset with only one button:** play and pause only.
- **A voice sample playing when the app is hidden:** the sample stops (it
  is short and only makes sense on screen).
- **The phone's speech engine is killed in the background** (seen on some
  phones): reading fails with ST-13's error, and the media controls show it
  as paused.
- **Low battery saver on:** reading still goes on.
- **Android 13 and later:** the media notification does not need the
  notification permission. Shravya does not ask for it.

## 6. Checks and thresholds

| Measure | Threshold |
|---|---|
| Media buttons (unit tests, fake media session) | Play, Pause, Back 15, Forward 15, Stop, next and previous call the same actions as the player |
| Lines (unit tests) | Title and "section · Page X of N" right, also with no sections; change with the page and section |
| Interruptions (unit tests, fake events) | Each kind in 4.5: pause, and resume only where 4.5 says; paused or stopped by the user stays so; two in a row |
| Ending (unit tests) | Stop, finish and leaving the preview remove the media controls |
| ST-13 and ST-14 tests and goldens | Still pass (the ST-13 test "going to the background pauses" changes to "goes on") |
| On the Nord, screen locked | Reads 30 minutes with the screen locked; gaps between chunks ≤ 150 ms, as on screen |
| On the Nord, another app open | Reads 10 minutes with another app in front |
| On the Nord and the Pixel 10a, by hand | Lock screen and notification lines and buttons; a Bluetooth or wired headset's buttons; a call; an alarm; music started in another app; headphones unplugged; swiping the app away; TalkBack |
| iOS | Builds in CI (see Q5 for what cannot be checked) |

## 7. Errors

No new messages. A failure while hidden is ST-13's failure, shown in the
app when the user comes back; the media controls show reading as paused.

## 8. Acceptance criteria

1. Reading goes on in the background and with the screen locked (4.1).
2. The lock screen and notification show the title, section and page,
   with Play / Pause, Back 15, Forward 15 and Stop (4.2, 4.3).
3. Headphone and Bluetooth buttons work (4.4).
4. Calls and other sounds pause reading, and it resumes or not as 4.5
   says.
5. Stop, finishing and swiping the app away end it cleanly (4.6).
6. The checks in section 6 pass on Android, and the iOS build compiles.

## 9. Open questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | How is this built? | **`audio_service`** for the media controls and for keeping the app running (on Android, a media playback foreground service; on iOS, Now Playing and the remote commands), and **`audio_session`** for interruptions and unplugged headphones. Both are well used and cover Android and iOS. The speech itself stays with `flutter_tts`. Writing this natively would mean Kotlin and Swift code for each part, with no Mac to try the Swift. |
| Q2 | What do next and previous do on headphones and the lock screen: 15 seconds or a section? | **15 seconds**, both places. That is what podcast and audiobook apps do, and the lock screen shows the 15-second icons. One press then always means the same small move; a wrong press costs 15 seconds, not a chapter. Sections stay in the app. |
| Q3 | After a call or an alarm, resume on its own? | **Yes, when the phone says the interruption is over and reading was playing before** (Android's short focus loss, iOS's "should resume"). Never after another app took the sound for good, or after headphones were unplugged. That is each platform's own rule. |
| Q4 | What do Stop and finishing look like in the media controls? | **Stop and finishing remove them.** On iOS there is no Stop on the lock screen, so Pause is it; the paused controls stay until the user opens Shravya or another app plays. Simple, and nothing is left behind. |
| Q5 | iOS cannot be tried by hand: there is no Mac and no iPhone. Is that acceptable? | **Build in CI, and say plainly in the verification what was not tried on an iPhone.** A known risk: iOS shows Now Playing only for apps that play sound through their audio session, and the phone's speech may not count. If so, the fix is a known one (a silent sound kept playing under the speech), but it cannot be checked here. If you can borrow an iPhone later, a TestFlight build could check it (that needs an Apple developer account). |
| Q6 | Should reading also go on when the user moves to another tab in the app? | **Not in ST-15.** There is no player outside the preview yet, so the user would hear reading with no visible control in the app. Moving tabs stops reading, as today. A small player on every tab can come with the library work later. |
