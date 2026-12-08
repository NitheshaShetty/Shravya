#!/usr/bin/env bash
# ST-19 D2: a 2-minute sleep timer with the screen locked, 5 times, in
# profile mode (about 12 minutes).
# Usage (from app/, in Git Bash): tool/nord_sleep_test.sh <device> [runs]
# The phone must be unlocked when it starts. The script never unlocks it.
# Result: "ST-19 D2 {...}", the seconds after the timer's time.
# flutter removes the app from the phone when it ends.
set -uo pipefail
export MSYS_NO_PATHCONV=1
dev="$1"
adb="${LOCALAPPDATA:-}/Android/Sdk/platform-tools/adb"
[ -x "$adb" ] || adb=adb
log=build/st19_drive.log
mkdir -p build
: > "$log"

flutter drive --profile -d "$dev" \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/sleep_test.dart \
  --dart-define=SLEEP_RUNS="${2:-5}" > "$log" 2>&1 &
drive=$!
until grep -q "ST19 PLAYING" "$log"; do
  if ! kill -0 "$drive" 2> /dev/null; then
    echo "flutter drive ended before reading started"; tail -30 "$log"; exit 1
  fi
  sleep 2
done
"$adb" -s "$dev" shell input keyevent KEYCODE_SLEEP
wait "$drive"
code=$?
"$adb" -s "$dev" shell dumpsys power | grep -m1 mWakefulness=
grep -E "ST19 run|ST-19 D2|All tests passed|Some tests failed|Expected|Actual" "$log"
exit "$code"
