# dockerfile-generator

Generate optimized, multi-stage Dockerfiles for Node.js, Python, Go, Rust, and Java projects.

## Quick Start

```bash
./scripts/run.sh --lang node
./scripts/run.sh --lang python --framework flask --port 5000
./scripts/run.sh --lang go > Dockerfile
```

## Pipeline

```bash
./scripts/run.sh --lang node | ./scripts/validate.sh > Dockerfile
```

## Testing

```bash
./scripts/test.sh
```

## Prerequisites

- Bash 4+
