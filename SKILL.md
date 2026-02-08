---
name: dockerfile-generator
description: Generates optimized, multi-stage Dockerfiles with best practices for any supported language and framework.
version: 0.1.0
license: Apache-2.0
---

# Dockerfile Generator

## Purpose

Generate production-ready, multi-stage Dockerfiles optimized for layer caching, image size, and security. Given a language (and optional framework), this skill produces a Dockerfile following current best practices including non-root user setup, health checks, and minimal final images.

## Instructions

When invoked, follow these steps:

1. **Identify the target language and framework.** Accept one of: `node`, `python`, `go`, `rust`, `java`. An optional framework hint (e.g., `express`, `flask`, `gin`, `actix`, `spring`) refines the template.

2. **Run the generator script.** Execute `scripts/run.sh <language> [framework]` to produce the Dockerfile content to stdout.

3. **Write the output.** Save the generated Dockerfile to the user's desired location (default: `./Dockerfile`).

## Inputs

| Input       | Required | Description                                      |
|-------------|----------|--------------------------------------------------|
| `language`  | Yes      | One of: `node`, `python`, `go`, `rust`, `java`  |
| `framework` | No       | Framework hint (e.g., `express`, `flask`, `gin`) |
| `--port`    | No       | Application port for EXPOSE/healthcheck (default: 3000 for node, 8000 for python, 8080 for go/java, 8080 for rust) |
| `--output`  | No       | Output file path (default: stdout)               |

## Outputs

A complete multi-stage Dockerfile printed to stdout (or written to `--output`). Every generated Dockerfile includes:

- Multi-stage build (builder + runtime stages)
- Dependency caching layer (copies lockfile first)
- Non-root user (`appuser`) in the runtime stage
- `HEALTHCHECK` instruction
- Minimal runtime image (alpine or distroless where appropriate)
- `.dockerignore` recommendations printed as comments

## Constraints

- Requires `bash` (no external dependencies).
- Does not inspect the user's project files — it generates a template based on language/framework conventions.
- The generated Dockerfile is a starting point; users should adjust paths and commands for their specific project.
