#!/usr/bin/env bash
set -euo pipefail

RUNNER_DIR="$HOME/openclaw-runner"

echo "=== Updating OpenClaw ==="
cd "$RUNNER_DIR"
docker-compose pull openclaw-gateway
docker-compose up -d --no-deps openclaw-gateway
docker-compose ps openclaw-gateway
echo "Update complete."
