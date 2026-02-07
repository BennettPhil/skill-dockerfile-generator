#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

usage() {
  cat <<'USAGE'
Usage: run.sh --lang <language> [OPTIONS]

Generate an optimized, multi-stage Dockerfile.

Options:
  --lang <language>      Language: node, python, go, rust, java. Required.
  --framework <name>     Framework hint (e.g., express, flask, gin). Optional.
  --port <port>          Application port (default: 3000)
  --entrypoint <cmd>     Override the default entrypoint command
  --help                 Show this help message

Supported languages:
  node      Node.js (Alpine-based, multi-stage)
  python    Python (slim, multi-stage)
  go        Go (scratch final image)
  rust      Rust (scratch/distroless final image)
  java      Java (Eclipse Temurin, multi-stage with Gradle/Maven)

Examples:
  run.sh --lang node
  run.sh --lang python --framework flask --port 5000
  run.sh --lang go --entrypoint "./myapp"
USAGE
}

LANG=""
FRAMEWORK=""
PORT="${DOCKER_PORT:-3000}"
ENTRYPOINT=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --lang) LANG="$2"; shift 2 ;;
    --framework) FRAMEWORK="$2"; shift 2 ;;
    --port) PORT="$2"; shift 2 ;;
    --entrypoint) ENTRYPOINT="$2"; shift 2 ;;
    --help) usage; exit 0 ;;
    *) echo "Error: Unknown option: $1" >&2; usage >&2; exit 1 ;;
  esac
done

if [ -z "$LANG" ]; then
  echo "Error: --lang is required." >&2
  usage >&2
  exit 1
fi

export LANG FRAMEWORK PORT ENTRYPOINT
"$SCRIPT_DIR/generate.sh"
