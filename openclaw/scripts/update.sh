#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
cd "$PROJECT_DIR"

echo "=== Updating OpenClaw ==="
sudo docker compose pull openclaw-gateway
sudo docker compose up --detach --no-deps openclaw-gateway
sudo docker compose ps openclaw-gateway
echo "Update complete."
