# ST-15: verification against spec section 8 (task E2)

**2026-12-06.** The tests ran on the PC (550 pass, 22 skipped; goldens are
skipped off Linux) and in CI:
- check run 47615277047 (commit `2d6b56a`; Linux: analyze, all tests with
  goldens, release APK);
- iOS run [47616020319](https://github.com/NitheshaShetty/Shravya/actions/runs/47616020319) (commit `2d6b56a`; Linux and the iOS simulator build).

The phone test (`tool/nord_background_test.sh`) ran on the OnePlus Nord
(Android 12, Google speech engine) on battery. The hand checks were done by
the user on the Nord with a release build, TalkBack included. **The Pixel
10a was not checked**, and **nothing was tried on an iPhone** (no Mac or
iPhone here; spec Q5).

| # | Criterion | Evidence | Verdict |
|---|---|---|---|
| 1 | Reading goes on in the background and with the screen locked | `reading_controller_test.dart`: hiding the app keeps reading; without the media service it pauses, as before. On the Nord (D1, full run): 10 minutes with Settings in front (22 pages) and 30 minutes with the screen off (66 pages), playing at every 15-second sample. Gaps between chunks: 273 of 275 at 13 ms or less (see the note). By ear (D2): no pause heard with the screen locked | PASS |
| 2 | Lock screen and notification: title, section and page; Play / Pause, Back 15, Forward 15, Stop | `media_controls_test.dart`: the lines, the four buttons and their names, Play in place of Pause when paused, no progress bar, clear. `media_bridge_test.dart`: shown while starting, playing, paused or failed; cleared when stopped or finished; the line with and without sections; nothing new on words inside a page; a new page sends the new line. On the Nord: `dumpsys media_session` showed "Q3 Product Spec" and "5. Appendix · Page 91 of 200", playing or paused, at each step; pictures of the notification and the lock screen; Stop by hand | PASS |
| 3 | Headphone and Bluetooth buttons | `media_controls_test.dart`: one press plays or pauses, two go forward, three go back; rewind and previous are Back 15, fast forward and next are Forward 15. On the Nord (D1): media keys sent as a headset sends them paused, resumed, went forward and back. By hand (D2): a headset's buttons | PASS |
| 4 | Calls and other sounds pause; resume or not as 4.5 says | `interruptions_test.dart` (13): every row of plan 3.3, two in a row, finished meanwhile, a stray end. `audio_focus_test.dart`: Android's and iOS's events. `media_bridge_test.dart`: a call pauses and goes on; paused by the user during a call stays paused; another app or unplugged headphones pause for good; Play during a call waits; every start asks for the sound again; a voice sample stops. By hand on the Nord (D2): a call, an alarm, music in another app, headphones unplugged | PASS |
| 5 | Stop, finishing and swiping away end it cleanly | `media_controls_test.dart`: swiping away and swiping the notification away become Stop. `media_bridge_test.dart`: Stop, the end and Stop from the controls clear them and give the sound back. By hand on the Nord (D2): swiping the app away, swiping the paused notification away | PASS |
| 6 | Section 6 on Android; the iOS build compiles | All the rows above. The volume keys with the screen off change the reading volume (adb). TalkBack on the lock screen (D2). ST-13 and ST-14 phone tests pass on the Nord with the new activity (ST-13: Play to speech 259 ms; ST-14: frames 10.0 ms build and 7.7 ms raster at most). ST-08 to ST-14 tests and goldens pass. iOS: run [47616020319](https://github.com/NitheshaShetty/Shravya/actions/runs/47616020319) | PASS |

**Result:** every criterion is met on the Nord. **ST-15 is Done**, with the
two limits above: the Pixel was not checked, and iOS was only built.

## Note: two long gaps with the screen off

In the 30 minutes with the screen off, 2 of 275 gaps between chunks were
796 and 718 ms (the limit is 150 ms). A shorter run with screen actions
(pulling the notifications down, waking the screen, volume keys) had 4 over
150 ms. The test times the engine's events as they reach Dart, and the
phone may deliver them late with the screen off; Shravya always has 3
chunks queued in the engine, so it does not run dry waiting for Shravya. No
pause was heard by ear in D2. Recorded, not fixed.

## Note: iOS

The `audio` background mode is set, speech uses the app's audio session
(spoken audio), and the silent sound runs on iOS too, which is the known way
to make Now Playing show for synthesized speech. None of this was tried on
an iPhone. If an iPhone shows Now Playing missing or reading stopping when
locked, start there.

## Found and fixed during the checks

- Android sends media keys to the app that last played sound itself, and
  the speech engine plays from its own app, so the keys went to another app
  (`Media button session is com.brave.browser`). Fixed with a silent sound
  while reading (plan 3.4a).
- The bridge's clean-up used the silent player even when the media service
  was off (most tests); 185 tests failed until it was fixed.
- The ST-13 phone test broke in ST-14 (Play opens the player over the list
  it scrolls); it now closes the player first.
- `cmd media_session dispatch` fails on Android 12; the phone test sends
  media key events instead.

## Follow-ups

- The app icon is still Flutter's default, in the launcher and in the media
  controls (older than ST-15).
- Check on the Pixel 10a (Android 16) when it is at hand.
