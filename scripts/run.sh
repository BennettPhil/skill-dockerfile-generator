#!/usr/bin/env bash
set -euo pipefail

# Dockerfile Generator — produces optimized multi-stage Dockerfiles
# Usage: run.sh <language> [framework] [--port PORT] [--output FILE]

usage() {
  cat <<'EOF'
Usage: run.sh <language> [framework] [OPTIONS]

Languages: node, python, go, rust, java

Options:
  --port PORT    Application port (default varies by language)
  --output FILE  Write to file instead of stdout
  --help         Show this help message

Examples:
  run.sh node express
  run.sh python flask --port 5000
  run.sh go gin --output Dockerfile
  run.sh rust actix
  run.sh java spring --port 8080
EOF
  exit 0
}

# --- Parse arguments ---
LANGUAGE=""
FRAMEWORK=""
PORT=""
OUTPUT=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --help) usage ;;
    --port) PORT="$2"; shift 2 ;;
    --output) OUTPUT="$2"; shift 2 ;;
    -*)
      echo "Error: Unknown option $1" >&2
      exit 1
      ;;
    *)
      if [[ -z "$LANGUAGE" ]]; then
        LANGUAGE="$1"
      elif [[ -z "$FRAMEWORK" ]]; then
        FRAMEWORK="$1"
      else
        echo "Error: Unexpected argument '$1'" >&2
        exit 1
      fi
      shift
      ;;
  esac
done

if [[ -z "$LANGUAGE" ]]; then
  echo "Error: Language is required. Run with --help for usage." >&2
  exit 1
fi

# --- Default ports ---
DEFAULT_PORT=8080
if [[ "$LANGUAGE" = "node" ]]; then
  DEFAULT_PORT=3000
elif [[ "$LANGUAGE" = "python" ]]; then
  DEFAULT_PORT=8000
fi

PORT="${PORT:-$DEFAULT_PORT}"

# --- Validate language ---
if [[ "$LANGUAGE" != "node" && "$LANGUAGE" != "python" && "$LANGUAGE" != "go" && "$LANGUAGE" != "rust" && "$LANGUAGE" != "java" ]]; then
  echo "Error: Unsupported language '$LANGUAGE'. Supported: node, python, go, rust, java" >&2
  exit 1
fi

# --- Generator functions ---

generate_node() {
  cat <<EOF
# ---- Build Stage ----
FROM node:20-alpine AS builder
WORKDIR /app

# Cache dependencies
COPY package.json package-lock.json* yarn.lock* pnpm-lock.yaml* ./
RUN if [ -f pnpm-lock.yaml ]; then npm install -g pnpm && pnpm install --frozen-lockfile; \\
    elif [ -f yarn.lock ]; then yarn install --frozen-lockfile; \\
    else npm ci; fi

COPY . .
RUN npm run build 2>/dev/null || true

# ---- Runtime Stage ----
FROM node:20-alpine AS runtime
WORKDIR /app

RUN addgroup -S appgroup && adduser -S appuser -G appgroup

COPY --from=builder /app/node_modules ./node_modules
COPY --from=builder /app/package.json ./
COPY --from=builder /app/dist ./dist
COPY --from=builder /app/src ./src

USER appuser
EXPOSE ${PORT}

HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \\
  CMD wget -qO- http://localhost:${PORT}/health || exit 1

CMD ["node", "dist/index.js"]

# .dockerignore recommendations:
# node_modules
# .git
# *.md
# .env*
# Dockerfile
# .dockerignore
EOF
}

generate_python() {
  local cmd="gunicorn -b 0.0.0.0:${PORT} app:app"
  if [[ "${FRAMEWORK}" = "fastapi" || "${FRAMEWORK}" = "starlette" ]]; then
    cmd="uvicorn main:app --host 0.0.0.0 --port ${PORT}"
  fi

  cat <<EOF
# ---- Build Stage ----
FROM python:3.12-slim AS builder
WORKDIR /app

RUN python -m venv /opt/venv
ENV PATH="/opt/venv/bin:\$PATH"

# Cache dependencies
COPY requirements*.txt ./
RUN pip install --no-cache-dir -r requirements.txt

COPY . .

# ---- Runtime Stage ----
FROM python:3.12-slim AS runtime
WORKDIR /app

RUN groupadd -r appgroup && useradd -r -g appgroup appuser

COPY --from=builder /opt/venv /opt/venv
COPY --from=builder /app .

ENV PATH="/opt/venv/bin:\$PATH"
ENV PYTHONDONTWRITEBYTECODE=1
ENV PYTHONUNBUFFERED=1

USER appuser
EXPOSE ${PORT}

HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \\
  CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:${PORT}/health')" || exit 1

CMD ${cmd}

# .dockerignore recommendations:
# __pycache__
# *.pyc
# .venv
# .git
# *.md
# .env*
# Dockerfile
EOF
}

generate_go() {
  cat <<EOF
# ---- Build Stage ----
FROM golang:1.22-alpine AS builder
WORKDIR /app

RUN apk add --no-cache git ca-certificates

# Cache dependencies
COPY go.mod go.sum ./
RUN go mod download

COPY . .
RUN CGO_ENABLED=0 GOOS=linux go build -ldflags="-s -w" -o /app/server .

# ---- Runtime Stage ----
FROM alpine:3.19 AS runtime
WORKDIR /app

RUN apk add --no-cache ca-certificates && \\
    addgroup -S appgroup && adduser -S appuser -G appgroup

COPY --from=builder /app/server .

USER appuser
EXPOSE ${PORT}

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \\
  CMD wget -qO- http://localhost:${PORT}/health || exit 1

ENTRYPOINT ["./server"]

# .dockerignore recommendations:
# .git
# *.md
# vendor/
# Dockerfile
# .env*
EOF
}

generate_rust() {
  local bin_name="${FRAMEWORK:-app}"
  cat <<EOF
# ---- Build Stage ----
FROM rust:1.77-alpine AS builder
WORKDIR /app

RUN apk add --no-cache musl-dev

# Cache dependencies with dummy build
COPY Cargo.toml Cargo.lock ./
RUN mkdir src && echo 'fn main() {}' > src/main.rs && cargo build --release && rm -rf src

COPY . .
RUN cargo build --release

# ---- Runtime Stage ----
FROM alpine:3.19 AS runtime
WORKDIR /app

RUN apk add --no-cache ca-certificates && \\
    addgroup -S appgroup && adduser -S appuser -G appgroup

COPY --from=builder /app/target/release/${bin_name} ./server

USER appuser
EXPOSE ${PORT}

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \\
  CMD wget -qO- http://localhost:${PORT}/health || exit 1

ENTRYPOINT ["./server"]

# .dockerignore recommendations:
# target/
# .git
# *.md
# Dockerfile
# .env*
EOF
}

generate_java() {
  cat <<EOF
# ---- Build Stage ----
FROM eclipse-temurin:21-jdk-alpine AS builder
WORKDIR /app

# Copy build files
COPY . .

# Build with Gradle or Maven
RUN if [ -f gradlew ]; then chmod +x gradlew && ./gradlew bootJar --no-daemon; \\
    elif [ -f mvnw ]; then chmod +x mvnw && ./mvnw package -DskipTests -q; \\
    fi

# ---- Runtime Stage ----
FROM eclipse-temurin:21-jre-alpine AS runtime
WORKDIR /app

RUN addgroup -S appgroup && adduser -S appuser -G appgroup

# Copy jar from Gradle or Maven output
COPY --from=builder /app/build/libs/*.jar app.jar

USER appuser
EXPOSE ${PORT}

HEALTHCHECK --interval=30s --timeout=3s --start-period=30s --retries=3 \\
  CMD wget -qO- http://localhost:${PORT}/actuator/health || exit 1

ENTRYPOINT ["java", "-jar", "app.jar"]

# .dockerignore recommendations:
# .git
# *.md
# build/
# target/
# .gradle/
# Dockerfile
# .env*
EOF
}

# --- Generate ---
if [[ "$LANGUAGE" = "node" ]]; then
  output=$(generate_node)
elif [[ "$LANGUAGE" = "python" ]]; then
  output=$(generate_python)
elif [[ "$LANGUAGE" = "go" ]]; then
  output=$(generate_go)
elif [[ "$LANGUAGE" = "rust" ]]; then
  output=$(generate_rust)
elif [[ "$LANGUAGE" = "java" ]]; then
  output=$(generate_java)
fi

if [[ -n "$OUTPUT" ]]; then
  echo "$output" > "$OUTPUT"
  echo "Dockerfile written to $OUTPUT" >&2
else
  echo "$output"
fi
