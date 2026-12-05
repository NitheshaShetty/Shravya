#!/usr/bin/env bash
# ST-13 F2: reading with the real engine on a phone, in profile mode.
# Usage (from app/): tool/nord_reading_test.sh <device>   e.g. 192.168.137.79:41605
# Results: printed as "ST-13 F2 {...}" and in build/integration_response_data.json.
# flutter removes the app from the phone when it ends.
set -euo pipefail
export MSYS_NO_PATHCONV=1
flutter drive --profile -d "$1" \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/reading_test.dart
