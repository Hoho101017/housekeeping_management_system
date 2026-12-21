#!/usr/bin/env bash
# Fails the build when line coverage is below the minimum.
# Usage: scripts/check_coverage.sh [path/to/lcov.info] [minimum_percent]
set -euo pipefail

LCOV_FILE="${1:-coverage/lcov.info}"
MIN_PERCENT="${2:-70}"

if [[ ! -f "$LCOV_FILE" ]]; then
  echo "::error::Coverage file not found: $LCOV_FILE"
  exit 1
fi

# Count lines for app code only; generated files are excluded.
read -r total_lines hit_lines < <(awk -F: '
  /^SF:/ {
    file = substr($0, 4)
    skip = (file ~ /\.g\.dart$/ || file ~ /\.freezed\.dart$/ || file ~ /\.mocks\.dart$/ || file ~ /\/generated\//)
  }
  /^LF:/ { if (!skip) total += substr($0, 4) }
  /^LH:/ { if (!skip) hit += substr($0, 4) }
  END { print total + 0, hit + 0 }
' "$LCOV_FILE")

if [[ "$total_lines" -eq 0 ]]; then
  echo "::error::No instrumented lines found in $LCOV_FILE"
  exit 1
fi

percent=$(awk -v h="$hit_lines" -v t="$total_lines" 'BEGIN { printf "%.2f", (h * 100) / t }')
echo "Line coverage: ${percent}% (${hit_lines}/${total_lines} lines). Required: ${MIN_PERCENT}%."

if awk -v p="$percent" -v m="$MIN_PERCENT" 'BEGIN { exit !(p + 0 < m + 0) }'; then
  echo "::error::Line coverage ${percent}% is below the required ${MIN_PERCENT}%."
  exit 1
fi
