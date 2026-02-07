#!/usr/bin/env bash
set -euo pipefail

# Core Dockerfile template generator
# Reads LANG, FRAMEWORK, PORT, ENTRYPOINT from environment

LANG="${LANG:-}"
FRAMEWORK="${FRAMEWORK:-}"
PORT="${PORT:-3000}"
ENTRYPOINT="${ENTRYPOINT:-}"

generate_node() {
  local entry="${ENTRYPOINT:-node server.js}"
  cat <<EOF
# --- Build stage ---
FROM node:20-alpine AS builder

WORKDIR /app

# Install dependencies first (layer caching)
COPY package*.json ./
RUN npm ci --only=production

# Copy application source
COPY . .

# --- Production stage ---
FROM node:20-alpine AS production

# Security: run as non-root user
RUN addgroup -g 1001 appgroup && \\
    adduser -u 1001 -G appgroup -D appuser

WORKDIR /app

# Copy only production artifacts
COPY --from=builder --chown=appuser:appgroup /app .

USER appuser

EXPOSE ${PORT}

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \\
  CMD wget --no-verbose --tries=1 --spider http://localhost:${PORT}/health || exit 1

CMD [$(printf '"%s"' "$entry" | sed 's/ /", "/g')]
EOF
}

generate_python() {
  local entry="${ENTRYPOINT:-python app.py}"
  local pip_cmd="pip install --no-cache-dir -r requirements.txt"
  if [ "$FRAMEWORK" = "flask" ]; then
    entry="${ENTRYPOINT:-gunicorn --bind 0.0.0.0:${PORT} app:app}"
  elif [ "$FRAMEWORK" = "fastapi" ]; then
    entry="${ENTRYPOINT:-uvicorn app:app --host 0.0.0.0 --port ${PORT}}"
  fi

  cat <<EOF
# --- Build stage ---
FROM python:3.12-slim AS builder

WORKDIR /app

# Install dependencies first (layer caching)
COPY requirements.txt ./
RUN pip install --no-cache-dir --prefix=/install -r requirements.txt

# --- Production stage ---
FROM python:3.12-slim AS production

# Security: run as non-root user
RUN groupadd -g 1001 appgroup && \\
    useradd -u 1001 -g appgroup -m appuser

WORKDIR /app

# Copy installed packages from builder
COPY --from=builder /install /usr/local

# Copy application source
COPY --chown=appuser:appgroup . .

USER appuser

EXPOSE ${PORT}

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \\
  CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:${PORT}/health')" || exit 1

CMD [$(printf '"%s"' "$entry" | sed 's/ /", "/g')]
EOF
}

generate_go() {
  local entry="${ENTRYPOINT:-/app}"
  cat <<EOF
# --- Build stage ---
FROM golang:1.22-alpine AS builder

WORKDIR /src

# Install dependencies first (layer caching)
COPY go.mod go.sum ./
RUN go mod download

# Copy source and build
COPY . .
RUN CGO_ENABLED=0 GOOS=linux go build -ldflags="-s -w" -o /app .

# --- Production stage ---
FROM scratch AS production

# Import CA certificates for HTTPS
COPY --from=builder /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/

# Copy binary
COPY --from=builder /app /app

EXPOSE ${PORT}

ENTRYPOINT ["${entry}"]
EOF
}

generate_rust() {
  local entry="${ENTRYPOINT:-/app}"
  cat <<EOF
# --- Build stage ---
FROM rust:1.77-slim AS builder

WORKDIR /src

# Create a dummy project to cache dependencies
COPY Cargo.toml Cargo.lock ./
RUN mkdir src && echo "fn main() {}" > src/main.rs && \\
    cargo build --release && \\
    rm -rf src

# Copy actual source and rebuild
COPY . .
RUN touch src/main.rs && cargo build --release

# --- Production stage ---
FROM debian:bookworm-slim AS production

# Security: run as non-root user
RUN groupadd -g 1001 appgroup && \\
    useradd -u 1001 -g appgroup -m appuser

# Install CA certs and minimal runtime deps
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates && \\
    rm -rf /var/lib/apt/lists/*

COPY --from=builder /src/target/release/app ${entry}

USER appuser

EXPOSE ${PORT}

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \\
  CMD curl -f http://localhost:${PORT}/health || exit 1

ENTRYPOINT ["${entry}"]
EOF
}

generate_java() {
  local entry="${ENTRYPOINT:-java -jar app.jar}"
  cat <<EOF
# --- Build stage ---
FROM eclipse-temurin:21-jdk AS builder

WORKDIR /src

# Copy build files first (layer caching)
COPY build.gradle* settings.gradle* pom.xml* mvnw* gradlew* ./
COPY gradle/ gradle/ 2>/dev/null || true
COPY .mvn/ .mvn/ 2>/dev/null || true

# Download dependencies
RUN if [ -f "gradlew" ]; then ./gradlew dependencies --no-daemon; \\
    elif [ -f "mvnw" ]; then ./mvnw dependency:go-offline; fi

# Copy source and build
COPY . .
RUN if [ -f "gradlew" ]; then ./gradlew bootJar --no-daemon; \\
    elif [ -f "mvnw" ]; then ./mvnw package -DskipTests; fi

# --- Production stage ---
FROM eclipse-temurin:21-jre AS production

# Security: run as non-root user
RUN groupadd -g 1001 appgroup && \\
    useradd -u 1001 -g appgroup -m appuser

WORKDIR /app

# Copy the built JAR
COPY --from=builder /src/build/libs/*.jar app.jar 2>/dev/null || \\
COPY --from=builder /src/target/*.jar app.jar 2>/dev/null || true

USER appuser

EXPOSE ${PORT}

HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \\
  CMD curl -f http://localhost:${PORT}/actuator/health || exit 1

CMD [$(printf '"%s"' "$entry" | sed 's/ /", "/g')]
EOF
}

case "$LANG" in
  node|nodejs)   generate_node ;;
  python)        generate_python ;;
  go|golang)     generate_go ;;
  rust)          generate_rust ;;
  java)          generate_java ;;
  *)
    echo "Error: Unsupported language: $LANG" >&2
    echo "Supported: node, python, go, rust, java" >&2
    exit 1
    ;;
esac
