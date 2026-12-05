#!/usr/bin/env bash
# ST-12 F2: the phone's real voices, in profile mode.
# Usage (from app/): tool/nord_voices_test.sh <device>   e.g. 192.168.137.88:37217
# Results: printed as "ST-12 F2 {...}" and in build/integration_response_data.json
# (with the raw voice list, for test/voices/fixtures/).
# flutter removes the app from the phone when it ends.
set -euo pipefail
export MSYS_NO_PATHCONV=1
flutter drive --profile -d "$1" \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/voices_test.dart
