#!/usr/bin/env bash
# ST-14 E2: the player with the real engine on a phone, in profile mode.
# Usage (from app/): tool/nord_player_test.sh <device>   e.g. 192.168.137.79:41605
# Results: printed as "ST-14 E2 {...}" and in build/integration_response_data.json.
# flutter removes the app from the phone when it ends.
set -euo pipefail
export MSYS_NO_PATHCONV=1
flutter drive --profile -d "$1" \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/player_test.dart
