---
name: dockerfile-generator
description: Generate optimized multi-stage Dockerfiles for Node.js, Python, Go, Rust, and Java projects
version: 0.1.0
license: Apache-2.0
---

# Dockerfile Generator

## Purpose

A composable tool that generates optimized, multi-stage Dockerfiles following best practices. Given a language and framework, it produces a Dockerfile with proper layer caching, security hardening (non-root user), and minimal image size. Supports Node.js, Python, Go, Rust, and Java.

## Scripts Overview

| Script | Description |
|--------|-------------|
| `scripts/run.sh` | Main entry point — generates a Dockerfile for the given language |
| `scripts/generate.sh` | Core Dockerfile template generator |
| `scripts/validate.sh` | Validates generated Dockerfiles for common issues |
| `scripts/install.sh` | Checks for required dependencies |
| `scripts/test.sh` | Runs tests against all supported languages |

## Pipeline Examples

```bash
# Generate and validate
./scripts/run.sh --lang node --framework express | ./scripts/validate.sh

# Generate, validate, and save
./scripts/run.sh --lang python --framework flask | ./scripts/validate.sh > Dockerfile
```

## Inputs and Outputs

**run.sh / generate.sh**:
- stdin: not used
- stdout: generated Dockerfile content
- args: `--lang <language>`, `--framework <framework>` (optional), `--port <port>` (optional)

**validate.sh**:
- stdin: Dockerfile content
- stdout: validation report or passthrough of valid Dockerfile
- exit: 0 if valid, 1 if issues found

## Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `DOCKER_BASE_IMAGE` | (per language) | Override the base image |
| `DOCKER_PORT` | `3000` | Application port to expose |
