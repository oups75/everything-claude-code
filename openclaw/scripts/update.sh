#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
cd "$PROJECT_DIR"

echo "=== Updating OpenClaw ==="
docker compose pull openclaw-gateway
docker compose up -d --no-deps openclaw-gateway
docker compose ps openclaw-gateway
echo "Update complete."
