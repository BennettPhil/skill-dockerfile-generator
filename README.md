# dockerfile-generator

Generates optimized, multi-stage Dockerfiles with best practices for any supported language and framework.

## Quick Start

```bash
./scripts/run.sh node express
./scripts/run.sh python flask --port 5000
./scripts/run.sh go gin --output Dockerfile
./scripts/run.sh rust actix
./scripts/run.sh java spring
```

## Supported Languages

- **Node.js** — Alpine-based, supports npm/yarn/pnpm lockfiles
- **Python** — Slim-based with virtualenv, supports Flask/FastAPI
- **Go** — Static binary with Alpine runtime
- **Rust** — Musl-based static binary with dependency caching
- **Java** — Temurin JDK/JRE with Gradle and Maven support

## Features

Every generated Dockerfile includes:

- Multi-stage build for minimal image size
- Dependency caching layer
- Non-root user (`appuser`)
- Health check endpoint
- `.dockerignore` recommendations

## Prerequisites

- `bash`
