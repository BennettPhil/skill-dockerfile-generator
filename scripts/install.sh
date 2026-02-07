#!/usr/bin/env bash
set -euo pipefail

# Check for required dependencies
MISSING=0

check_cmd() {
  if command -v "$1" >/dev/null 2>&1; then
    echo "  [OK] $1"
  else
    echo "  [MISSING] $1 - $2"
    MISSING=1
  fi
}

echo "Checking dependencies for dockerfile-generator..."
echo ""
check_cmd "bash" "Required (version 4+)"

echo ""
if [ "$MISSING" -eq 0 ]; then
  echo "All dependencies satisfied."
else
  echo "Some dependencies are missing. Install them and re-run."
  exit 1
fi
