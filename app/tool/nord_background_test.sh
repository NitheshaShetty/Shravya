#!/usr/bin/env bash
# ST-15 D1: reading in the background on a phone, in profile mode.
# Usage (from app/, in Git Bash): tool/nord_background_test.sh <device> [other] [locked]
#   other:  minutes with another app (Settings) in front, default 10
#   locked: minutes with the screen off, default 30
# The phone must be unlocked when it starts. The script never unlocks it.
#
# Timeline after the test prints "ST15 PLAYING":
#   0           Settings opens over Shravya
#   other       the screen turns off
#   other+locked  media keys (as a headset sends): play-pause, play-pause,
#               next, previous
#   then        the screen turns on (still locked)
# At each step the media session is read (dumpsys) and checked.
# Results: "ST-15 D1 {...}" and build/integration_response_data.json;
# the media session snapshots in build/st15_media_session.txt.
# flutter removes the app from the phone when it ends.
set -uo pipefail
export MSYS_NO_PATHCONV=1
dev="$1"
other="${2:-10}"
locked="${3:-30}"
adb="${LOCALAPPDATA:-}/Android/Sdk/platform-tools/adb"
[ -x "$adb" ] || adb=adb
log=build/st15_drive.log
snaps=build/st15_media_session.txt
mkdir -p build
: > "$snaps"
fails=0

session() { # $1: label. Prints and saves Shravya's media session.
  local s
  s=$("$adb" -s "$dev" shell dumpsys media_session | tr -d '\r' |
    awk '/app\.shravya/{f=1} f&&/metadata|state=PlaybackState/{print} /^$/{f=0}' | head -2)
  printf '== %s\n%s\n' "$1" "$s" >> "$snaps"
  printf '%s\n' "$s"
}

check() { # $1: label, $2: state number (3 playing, 2 paused), $3: text to find
  local s
  s=$(session "$1")
  if grep -q "state=$2" <<< "$s" && grep -q "$3" <<< "$s"; then
    echo "OK   $1"
  else
    echo "FAIL $1"; echo "$s"; fails=$((fails + 1))
  fi
}

# A headset's keys (cmd media_session dispatch needs a package on Android 12).
key() { "$adb" -s "$dev" shell input keyevent "$1"; }

flutter drive --profile -d "$dev" \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/background_test.dart \
  --dart-define=BG_OTHER="$other" --dart-define=BG_LOCKED="$locked" \
  > "$log" 2>&1 &
drive=$!

until grep -q "ST15 PLAYING" "$log"; do
  if ! kill -0 "$drive" 2> /dev/null; then
    echo "flutter drive ended before reading started"; tail -30 "$log"; exit 1
  fi
  sleep 2
done
start=$(date +%s)
at() { # waits until $1 seconds after "ST15 PLAYING"
  local now; now=$(date +%s)
  local wait=$(($1 - (now - start)))
  [ "$wait" -gt 0 ] && sleep "$wait"
}

"$adb" -s "$dev" shell am start -a android.settings.SETTINGS > /dev/null
at 60
check "another app in front" 3 "Q3 Product Spec"
at $((other * 60))
"$adb" -s "$dev" shell input keyevent KEYCODE_SLEEP
at $((other * 60 + 60))
check "screen off" 3 "Page "
at $((other * 60 + locked * 60))
check "screen off, at the end" 3 "Page "
key KEYCODE_MEDIA_PLAY_PAUSE; sleep 5
check "key: pause" 2 "Page "
key KEYCODE_MEDIA_PLAY_PAUSE; sleep 8
check "key: play" 3 "Page "
key KEYCODE_MEDIA_NEXT; sleep 6
key KEYCODE_MEDIA_PREVIOUS; sleep 6
"$adb" -s "$dev" shell input keyevent KEYCODE_WAKEUP

wait "$drive"
code=$?
grep -E "ST-15 D1|All tests passed|Some tests failed|Expected|Actual|reason" "$log" | tail -15
echo "media session checks failed: $fails"
[ "$code" -eq 0 ] && [ "$fails" -eq 0 ]
