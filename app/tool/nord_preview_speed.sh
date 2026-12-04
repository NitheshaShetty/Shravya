#!/usr/bin/env bash
# ST-10 E3: preview speed on the phone, in profile mode.
# Usage (from app/): tool/nord_preview_speed.sh <device>   e.g. 192.168.137.88:37217
# Results: printed as "ST-10 E3 {...}" and in build/integration_response_data.json.
set -euo pipefail
# Git Bash on Windows would turn the phone paths into Windows paths.
export MSYS_NO_PATHCONV=1
device="$1"
adb="${LOCALAPPDATA:-}/Android/Sdk/platform-tools/adb"
command -v adb >/dev/null && adb=adb
target=/sdcard/Android/data/app.shravya/files/st10
"$adb" -s "$device" shell mkdir -p "$target"
"$adb" -s "$device" push ../corpus/pdf/libreoffice-7.4-getting-started.pdf "$target/large.pdf"
flutter drive --profile -d "$device" \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/preview_speed_test.dart
"$adb" -s "$device" shell rm -rf "$target"  # Already gone if flutter removed the app.
