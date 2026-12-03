#!/usr/bin/env bash
# ST-09 G3: copies the test files to the phone and runs the import test.
# Usage (from app/): tool/nord_import_test.sh <device>   e.g. 192.168.137.88:37217
set -euo pipefail
# Git Bash on Windows would turn the phone paths into Windows paths.
export MSYS_NO_PATHCONV=1
device="$1"
adb="${LOCALAPPDATA:-}/Android/Sdk/platform-tools/adb"
command -v adb >/dev/null && adb=adb
target=/sdcard/Android/data/app.shravya/files/st09
"$adb" -s "$device" shell mkdir -p "$target"
"$adb" -s "$device" push ../corpus/pdf/acl-2020-main-703-bart.pdf "$target/paper.pdf"
"$adb" -s "$device" push test/import/fixtures/locked.pdf "$target/locked.pdf"
"$adb" -s "$device" push ../corpus/pdf/libreoffice-7.4-getting-started.pdf "$target/large.pdf"
flutter test integration_test/import_test.dart -d "$device"
"$adb" -s "$device" shell rm -rf "$target"  # Already gone if flutter removed the app.
