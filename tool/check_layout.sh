#!/usr/bin/env bash
set -euo pipefail

echo "Running 360x640 viewport @ textScale 1.3 layout verification..."
(
  cd mess_meter_flutter
  flutter test test/mess_meter_test.dart
)
echo "Layout checks passed."
