#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PASS=0
FAIL=0

check() {
  local desc="$1" expected="$2" actual="$3"
  if echo "$actual" | grep -qF -- "$expected"; then
    ((PASS++))
    echo "  PASS: $desc"
  else
    ((FAIL++))
    echo "  FAIL: $desc — expected to find '$expected'"
  fi
}

check_exit() {
  local desc="$1" expected_code="$2"
  shift 2
  set +e
  "$@" >/dev/null 2>&1
  local actual_code=$?
  set -e
  if [ "$expected_code" -eq "$actual_code" ]; then
    ((PASS++))
    echo "  PASS: $desc"
  else
    ((FAIL++))
    echo "  FAIL: $desc — expected exit $expected_code, got $actual_code"
  fi
}

echo "Testing dockerfile-generator"
echo "============================"

# --- Node.js ---
echo ""
echo "Node.js:"

output="$("$SCRIPT_DIR/run.sh" --lang node)"
check "node: has multi-stage FROM" "FROM node:20-alpine AS builder" "$output"
check "node: has production stage" "FROM node:20-alpine AS production" "$output"
check "node: copies package.json first" "COPY package*.json" "$output"
check "node: uses npm ci" "npm ci" "$output"
check "node: non-root user" "USER appuser" "$output"
check "node: has HEALTHCHECK" "HEALTHCHECK" "$output"
check "node: exposes port" "EXPOSE 3000" "$output"

# Custom port
output="$("$SCRIPT_DIR/run.sh" --lang node --port 8080)"
check "node: custom port" "EXPOSE 8080" "$output"

# --- Python ---
echo ""
echo "Python:"

output="$("$SCRIPT_DIR/run.sh" --lang python)"
check "python: has builder stage" "FROM python:3.12-slim AS builder" "$output"
check "python: copies requirements first" "COPY requirements.txt" "$output"
check "python: no-cache-dir" "--no-cache-dir" "$output"
check "python: non-root user" "USER appuser" "$output"
check "python: has HEALTHCHECK" "HEALTHCHECK" "$output"

# Flask framework
output="$("$SCRIPT_DIR/run.sh" --lang python --framework flask)"
check "python flask: uses gunicorn" "gunicorn" "$output"

# --- Go ---
echo ""
echo "Go:"

output="$("$SCRIPT_DIR/run.sh" --lang go)"
check "go: builder uses golang image" "FROM golang:1.22-alpine AS builder" "$output"
check "go: production uses scratch" "FROM scratch AS production" "$output"
check "go: copies go.mod first" "COPY go.mod go.sum" "$output"
check "go: static binary" "CGO_ENABLED=0" "$output"
check "go: strips binary" 'ldflags' "$output"
check "go: includes CA certs" "ca-certificates.crt" "$output"

# --- Rust ---
echo ""
echo "Rust:"

output="$("$SCRIPT_DIR/run.sh" --lang rust)"
check "rust: builder uses rust image" "FROM rust:1.77-slim AS builder" "$output"
check "rust: caches deps with dummy build" 'echo "fn main() {}"' "$output"
check "rust: release build" "cargo build --release" "$output"
check "rust: non-root user" "USER appuser" "$output"

# --- Java ---
echo ""
echo "Java:"

output="$("$SCRIPT_DIR/run.sh" --lang java)"
check "java: builder uses JDK" "eclipse-temurin:21-jdk" "$output"
check "java: production uses JRE" "eclipse-temurin:21-jre" "$output"
check "java: non-root user" "USER appuser" "$output"
check "java: has HEALTHCHECK" "HEALTHCHECK" "$output"

# --- Validation ---
echo ""
echo "Validation:"

"$SCRIPT_DIR/run.sh" --lang node | "$SCRIPT_DIR/validate.sh" >/dev/null 2>&1
check_exit "node passes validation" 0 "$SCRIPT_DIR/run.sh" --lang node

# --- Error cases ---
echo ""
echo "Error cases:"

check_exit "fails with no arguments" 1 "$SCRIPT_DIR/run.sh"
check_exit "fails with unsupported language" 1 "$SCRIPT_DIR/run.sh" --lang cobol

# Help
help_output="$("$SCRIPT_DIR/run.sh" --help 2>&1 || true)"
check "help shows usage" "Usage:" "$help_output"

echo ""
echo "============================"
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] || exit 1
