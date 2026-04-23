#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

echo "=== OpenClaw Setup ==="
echo "Project dir: $PROJECT_DIR"
cd "$PROJECT_DIR"

# --- Tailscale ---
echo ""
echo "[1/7] Checking Tailscale..."
if ! command -v tailscale &>/dev/null; then
  echo "Installing Tailscale..."
  curl -fsSL https://tailscale.com/install.sh | sh
fi

if ! tailscale status &>/dev/null; then
  echo "Starting Tailscale (browser auth required)..."
  sudo tailscale up --accept-routes
fi

TAILSCALE_IP=$(tailscale ip -4 2>/dev/null || echo "")
TAILSCALE_HOSTNAME=$(tailscale status --json 2>/dev/null | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('Self',{}).get('DNSName','').rstrip('.'))" 2>/dev/null || echo "")
echo "Tailscale IP: ${TAILSCALE_IP:-not available}"
echo "Tailscale hostname: ${TAILSCALE_HOSTNAME:-not available}"

# --- mkcert ---
echo ""
echo "[2/7] Setting up TLS certificates with mkcert..."
if ! command -v mkcert &>/dev/null; then
  echo "Installing mkcert..."
  sudo apt-get install -y libnss3-tools
  curl -Lo /tmp/mkcert "https://dl.filippo.io/mkcert/latest?for=linux/amd64"
  chmod +x /tmp/mkcert
  sudo mv /tmp/mkcert /usr/local/bin/mkcert
fi

mkcert -install

CERT_HOSTS="192.168.1.11 localhost 127.0.0.1"
[ -n "$TAILSCALE_IP" ] && CERT_HOSTS="$CERT_HOSTS $TAILSCALE_IP"
[ -n "$TAILSCALE_HOSTNAME" ] && CERT_HOSTS="$CERT_HOSTS $TAILSCALE_HOSTNAME"

if [ -f nginx/certs/openclaw.crt ]; then
  echo "TLS cert already exists — skipping generation."
else
  echo "Generating cert for: $CERT_HOSTS"
  cd nginx/certs
  # shellcheck disable=SC2086
  mkcert $CERT_HOSTS
  GENERATED_CERT=$(ls -1 *.pem 2>/dev/null | grep -v key | head -1)
  GENERATED_KEY=$(ls -1 *-key.pem 2>/dev/null | head -1)
  mv "$GENERATED_CERT" openclaw.crt
  mv "$GENERATED_KEY" openclaw.key
  chmod 600 openclaw.key
  cd "$PROJECT_DIR"
fi

# --- htpasswd ---
echo ""
echo "[3/7] Creating Basic Auth credentials..."
if ! command -v htpasswd &>/dev/null; then
  sudo apt-get install -y apache2-utils
fi

if [ ! -f nginx/.htpasswd ]; then
  echo ""
  echo ">>> Set password for OpenClaw web UI (https://192.168.1.11:4433):"
  read -rp "Username: " OPENCLAW_USER
  htpasswd -cB nginx/.htpasswd "$OPENCLAW_USER"
  chmod 600 nginx/.htpasswd
else
  echo "OpenClaw .htpasswd already exists — skipping."
fi

if [ ! -f nginx/.htpasswd.ollama ]; then
  echo ""
  echo ">>> Set password for Ollama API (https://192.168.1.11:4434):"
  read -rp "Username: " OLLAMA_USER
  htpasswd -cB nginx/.htpasswd.ollama "$OLLAMA_USER"
  chmod 600 nginx/.htpasswd.ollama
else
  echo "Ollama .htpasswd.ollama already exists — skipping."
fi

# --- .env ---
echo ""
echo "[4/7] Creating .env from template..."
if [ ! -f .env ]; then
  cp .env.example .env
  GATEWAY_TOKEN=$(openssl rand -hex 32)
  sed -i "s/changeme_generate_with_openssl_rand_hex_32/$GATEWAY_TOKEN/" .env
  echo ""
  echo ">>> Enter your Anthropic API key (sk-ant-...):"
  read -rp "ANTHROPIC_API_KEY: " ANT_KEY
  sed -i "s|sk-ant-\.\.\.|$ANT_KEY|" .env
  echo ""
  echo ">>> Enter your Discord Bot Token (leave blank to skip for now):"
  read -rp "DISCORD_BOT_TOKEN: " DISCORD_TOKEN
  if [ -n "$DISCORD_TOKEN" ]; then
    sed -i "s|DISCORD_BOT_TOKEN=\.\.\.|DISCORD_BOT_TOKEN=$DISCORD_TOKEN|" .env
  fi
fi
chmod 600 .env

# --- Permissions ---
echo ""
echo "[5/7] Setting permissions..."
mkdir -p data/openclaw/credentials
chmod 700 data/openclaw/credentials

# --- Ollama binding ---
echo ""
echo "[6/7] Ensuring Ollama listens on all interfaces for Docker access..."
if [ -f /etc/systemd/system/ollama.service.d/override.conf ] && grep -q "OLLAMA_HOST" /etc/systemd/system/ollama.service.d/override.conf 2>/dev/null; then
  echo "Ollama OLLAMA_HOST already set."
else
  sudo mkdir -p /etc/systemd/system/ollama.service.d
  sudo tee /etc/systemd/system/ollama.service.d/override.conf > /dev/null << 'EOF'
[Service]
Environment="OLLAMA_HOST=0.0.0.0:11434"
EOF
  sudo systemctl daemon-reload
  sudo systemctl restart ollama
  echo "Ollama restarted with OLLAMA_HOST=0.0.0.0:11434"
fi

# --- ufw ---
echo ""
echo "[7/7] Configuring firewall rules..."
if ! command -v ufw &>/dev/null; then
  echo "Installing ufw..."
  sudo apt-get install -y ufw
fi
sudo ufw allow in on enp2s0 to any port 4433 proto tcp comment "OpenClaw HTTPS LAN"
sudo ufw allow in on enp2s0 to any port 4434 proto tcp comment "Ollama HTTPS LAN"
sudo ufw allow in on enp2s0 to any port 80 proto tcp comment "OpenClaw HTTP redirect LAN"
if ip link show tailscale0 &>/dev/null; then
  sudo ufw allow in on tailscale0 to any port 4433 proto tcp comment "OpenClaw HTTPS Tailscale"
  sudo ufw allow in on tailscale0 to any port 4434 proto tcp comment "Ollama HTTPS Tailscale"
  sudo ufw allow in on tailscale0 to any port 80 proto tcp comment "OpenClaw HTTP redirect Tailscale"
fi
# Block direct Ollama access (only nginx proxy allowed)
sudo ufw deny in to any port 11434 proto tcp comment "Block direct Ollama"
sudo ufw --force enable

# --- Docker group ---
echo ""
echo "=== Ensuring docker group access ==="
if ! groups "$USER" | grep -q docker; then
  sudo usermod -aG docker "$USER"
  echo "Added $USER to docker group (takes effect on next login — using sudo docker for this session)"
fi

# --- Pull image and start ---
echo ""
echo "=== Pulling OpenClaw image ==="
sudo docker pull ghcr.io/openclaw/openclaw:latest

echo ""
echo "=== Starting services ==="
sudo docker compose up --detach

echo ""
echo "=== Setup complete! ==="
echo ""
echo "Access URLs:"
echo "  LAN:       https://192.168.1.11:4433"
echo "  Tailscale: https://${TAILSCALE_IP:-<tailscale-ip>}:4433"
[ -n "$TAILSCALE_HOSTNAME" ] && echo "  MagicDNS:  https://$TAILSCALE_HOSTNAME:4433"
echo ""
echo "Ollama API (for other apps):"
echo "  LAN:       https://192.168.1.11:4434"
echo "  Tailscale: https://${TAILSCALE_IP:-<tailscale-ip>}:4434"
echo ""
echo "Next steps:"
echo "  1. Run WhatsApp login:  docker exec -it openclaw-gateway openclaw channels login --channel whatsapp"
echo "  2. Set up Discord bot:  see docs/superpowers/plans/2026-04-23-openclaw-implementation.md Task 9"
echo "  3. Verify gateway:      curl -k -u <user>:<pass> https://192.168.1.11:4433/healthz"
