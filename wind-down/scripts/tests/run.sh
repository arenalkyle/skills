#!/usr/bin/env bash
# Tests for the wind-down scripts, the hook and the status line's saved limits.
# Run: wind-down/scripts/tests/run.sh. Without node, the status line tests are skipped.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")" || exit 1
for py in python3 python; do
  "$py" -c '' >/dev/null 2>&1 && exec "$py" test_wind_down.py "$@"
done
echo "no Python 3"; exit 1
