#!/usr/bin/env bash
# ST-18 F2: a start with 200 documents in the library, in profile mode.
# Usage (from app/): tool/nord_library_speed.sh <device>   e.g. 192.168.137.88:37217
# Results: printed as "ST-18 F2 {...}" and in build/integration_response_data.json.
# Like the other phone tests, this removes the app: reinstall it after.
set -euo pipefail
# Git Bash on Windows would turn the phone paths into Windows paths.
export MSYS_NO_PATHCONV=1
device="$1"
adb="${LOCALAPPDATA:-}/Android/Sdk/platform-tools/adb"
command -v adb >/dev/null && adb=adb
target=/sdcard/Android/data/app.shravya/files/st18
"$adb" -s "$device" shell mkdir -p "$target"
"$adb" -s "$device" push ../corpus/pdf/nist-sp-800-63-3.pdf "$target/doc.pdf"
flutter drive --profile -d "$device" \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/library_speed_test.dart
"$adb" -s "$device" shell rm -rf "$target"  # Already gone if flutter removed the app.
