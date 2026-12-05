#!/usr/bin/env bash
# ST-13 B3: the real engine's queue on a phone, in profile mode.
# Usage (from app/): tool/nord_reading_probe.sh <device>   e.g. 192.168.137.43:39887
# Results: printed as "ST-13 B3 {...}" and in build/integration_response_data.json.
# flutter removes the app from the phone when it ends.
set -euo pipefail
export MSYS_NO_PATHCONV=1
flutter drive --profile -d "$1" \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/reading_probe_test.dart
