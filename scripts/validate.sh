#!/usr/bin/env bash
set -euo pipefail

# Validate a Dockerfile from stdin
# Checks for common issues and best practices

usage() {
  cat <<'USAGE'
Usage: validate.sh [--strict]

Read a Dockerfile from stdin and validate it.

Options:
  --strict    Treat warnings as errors
  --help      Show this help message

Exit codes:
  0  Valid (or only warnings in non-strict mode)
  1  Errors found
USAGE
}

STRICT=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --strict) STRICT=true; shift ;;
    --help) usage; exit 0 ;;
    *) echo "Error: Unknown option: $1" >&2; exit 1 ;;
  esac
done

CONTENT="$(cat)"
ERRORS=0
WARNINGS=0

error() { echo "ERROR: $1" >&2; ((ERRORS++)); }
warn() { echo "WARNING: $1" >&2; ((WARNINGS++)); }

# Check for FROM instruction
if ! echo "$CONTENT" | grep -q "^FROM "; then
  error "No FROM instruction found"
fi

# Check for multi-stage build
FROM_COUNT=$(echo "$CONTENT" | grep -c "^FROM " || true)
if [ "$FROM_COUNT" -lt 2 ]; then
  warn "Not a multi-stage build (only $FROM_COUNT FROM instruction)"
fi

# Check for non-root USER
if ! echo "$CONTENT" | grep -q "^USER "; then
  warn "No USER instruction — container will run as root"
fi

# Check for HEALTHCHECK
if ! echo "$CONTENT" | grep -q "^HEALTHCHECK "; then
  warn "No HEALTHCHECK instruction"
fi

# Check for EXPOSE
if ! echo "$CONTENT" | grep -q "^EXPOSE "; then
  warn "No EXPOSE instruction"
fi

# Check for latest tag
if echo "$CONTENT" | grep -q "^FROM.*:latest"; then
  warn "Using ':latest' tag — pin a specific version for reproducibility"
fi

# Check for ADD instead of COPY
if echo "$CONTENT" | grep -q "^ADD "; then
  warn "Using ADD — prefer COPY unless you need tar extraction or URL fetching"
fi

# Check for apt-get without cleanup
if echo "$CONTENT" | grep -q "apt-get install" && ! echo "$CONTENT" | grep -q "rm -rf /var/lib/apt"; then
  warn "apt-get install without cleanup — add 'rm -rf /var/lib/apt/lists/*'"
fi

# Report
echo "" >&2
if [ "$ERRORS" -gt 0 ]; then
  echo "Validation: $ERRORS error(s), $WARNINGS warning(s)" >&2
  exit 1
elif [ "$WARNINGS" -gt 0 ] && [ "$STRICT" = true ]; then
  echo "Validation: $WARNINGS warning(s) (strict mode)" >&2
  exit 1
elif [ "$WARNINGS" -gt 0 ]; then
  echo "Validation: $WARNINGS warning(s), 0 errors — OK" >&2
  echo "$CONTENT"
else
  echo "Validation: passed" >&2
  echo "$CONTENT"
fi
