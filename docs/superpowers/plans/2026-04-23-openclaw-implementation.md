# OpenClaw Personal AI Assistant — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Deploy OpenClaw in Docker on `192.168.1.11` with nginx TLS proxy (ports 4433/4434), Tailscale external access, WhatsApp + Discord integrations, backed by Ollama and Claude API.

**Architecture:** nginx reverse-proxy sits in front of OpenClaw (port 4433) and Ollama (port 4434) with mkcert TLS + HTTP Basic Auth. OpenClaw runs as `openclaw-gateway` + `openclaw-cli` containers on an isolated Docker bridge network, connecting to the host's Ollama via `host-gateway`. Tailscale on the host provides encrypted external access; ufw blocks direct port exposure.

**Tech Stack:** Docker Compose, `ghcr.io/openclaw/openclaw:latest`, nginx:alpine, mkcert, Tailscale, ufw, Ollama (systemd on host), Anthropic API, Baileys (WhatsApp), Discord Bot API.

---

## File Map

| File | Responsibility |
|------|---------------|
| `openclaw/docker-compose.yml` | All services: openclaw-gateway, openclaw-cli, nginx |
| `openclaw/.env` | All secrets (chmod 600, gitignored) |
| `openclaw/.env.example` | Safe template with placeholder values |
| `openclaw/.gitignore` | Exclude secrets, certs, session data |
| `openclaw/nginx/nginx.conf` | TLS termination, basic auth, proxy to gateway + Ollama |
| `openclaw/nginx/.htpasswd` | Bcrypt credentials for OpenClaw web UI (chmod 600) |
| `openclaw/nginx/.htpasswd.ollama` | Bcrypt credentials for Ollama proxy (chmod 600) |
| `openclaw/nginx/certs/openclaw.crt` | mkcert self-signed TLS cert |
| `openclaw/nginx/certs/openclaw.key` | TLS private key (chmod 600) |
| `openclaw/data/openclaw/config/openclaw.json` | OpenClaw config: models, channels, agent defaults |
| `openclaw/scripts/setup.sh` | One-time setup: Tailscale, mkcert, htpasswd, ufw, docker compose up |
| `openclaw/scripts/update.sh` | Pull latest image and restart openclaw services |

---

## Task 1: Create Project Directory Structure

**Files:**
- Create: `openclaw/` (all subdirs)
- Create: `openclaw/.gitignore`
- Create: `openclaw/.env.example`

- [ ] **Step 1: Create directory tree**

```bash
cd /media/soloway/workspace/Devel/Tools/ai
mkdir -p openclaw/nginx/certs
mkdir -p openclaw/data/openclaw/config
mkdir -p openclaw/data/openclaw/credentials
mkdir -p openclaw/scripts
```

- [ ] **Step 2: Create .gitignore**

```bash
cat > openclaw/.gitignore << 'EOF'
.env
nginx/.htpasswd
nginx/.htpasswd.ollama
nginx/certs/
data/
EOF
```

- [ ] **Step 3: Create .env.example**

```bash
cat > openclaw/.env.example << 'EOF'
# Gateway auth token — generate with: openssl rand -hex 32
OPENCLAW_GATEWAY_TOKEN=changeme_generate_with_openssl_rand_hex_32

# AI provider keys
ANTHROPIC_API_KEY=sk-ant-...

# Messaging
DISCORD_BOT_TOKEN=...

# Timezone
TZ=Europe/Rome

# Ollama (internal — used by openclaw-gateway container)
OLLAMA_API_KEY=ollama-local
EOF
```

- [ ] **Step 4: Verify structure**

```bash
find openclaw -type d
```

Expected output:
```
openclaw
openclaw/nginx
openclaw/nginx/certs
openclaw/data
openclaw/data/openclaw
openclaw/data/openclaw/config
openclaw/data/openclaw/credentials
openclaw/scripts
```

- [ ] **Step 5: Commit**

```bash
cd /media/soloway/workspace/Devel/Tools/ai
git add openclaw/.gitignore openclaw/.env.example
git commit -m "feat: scaffold openclaw project structure"
```

---

## Task 2: Write OpenClaw Configuration File

**Files:**
- Create: `openclaw/data/openclaw/config/openclaw.json`

- [ ] **Step 1: Write openclaw.json**

```bash
cat > openclaw/data/openclaw/config/openclaw.json << 'EOF'
{
  "models": {
    "providers": {
      "ollama": {
        "baseUrl": "http://host-gateway:11434",
        "apiKey": "ollama-local"
      }
    }
  },
  "agents": {
    "defaults": {
      "model": {
        "primary": "ollama/llama3.3",
        "fallbacks": ["anthropic/claude-sonnet-4-6"]
      }
    }
  },
  "channels": {
    "whatsapp": {
      "dmPolicy": "pairing",
      "groupPolicy": "disabled"
    },
    "discord": {
      "enabled": true,
      "token": {
        "source": "env",
        "provider": "default",
        "id": "DISCORD_BOT_TOKEN"
      },
      "dmPolicy": "pairing",
      "groupPolicy": "allowlist",
      "allowBots": false,
      "historyLimit": 20,
      "dmHistoryLimit": 50
    }
  }
}
EOF
```

> **Note:** Replace `ollama/llama3.3` with whatever model you have pulled on Ollama (check with `ollama list` on the host). The Discord guild/user IDs are added in Task 9 after the bot is created.

- [ ] **Step 2: Verify JSON is valid**

```bash
python3 -m json.tool openclaw/data/openclaw/config/openclaw.json > /dev/null && echo "JSON valid"
```

Expected: `JSON valid`

- [ ] **Step 3: Commit**

```bash
cd /media/soloway/workspace/Devel/Tools/ai
git add openclaw/data/
git commit -m "feat: add openclaw.json with Ollama + Claude + WhatsApp + Discord config"
```

---

## Task 3: Write nginx Configuration

**Files:**
- Create: `openclaw/nginx/nginx.conf`

- [ ] **Step 1: Write nginx.conf**

```bash
cat > openclaw/nginx/nginx.conf << 'EOF'
events {
    worker_connections 1024;
}

http {
    # Redirect HTTP to HTTPS
    server {
        listen 80;
        server_name _;
        return 301 https://$host:4433$request_uri;
    }

    # OpenClaw web UI — port 4433
    server {
        listen 4433 ssl;
        server_name _;

        ssl_certificate     /etc/nginx/certs/openclaw.crt;
        ssl_certificate_key /etc/nginx/certs/openclaw.key;
        ssl_protocols       TLSv1.2 TLSv1.3;
        ssl_ciphers         HIGH:!aNULL:!MD5;

        auth_basic           "OpenClaw";
        auth_basic_user_file /etc/nginx/.htpasswd;

        location / {
            proxy_pass         http://openclaw-gateway:18789;
            proxy_http_version 1.1;
            proxy_set_header   Upgrade $http_upgrade;
            proxy_set_header   Connection "upgrade";
            proxy_set_header   Host $host;
            proxy_set_header   X-Real-IP $remote_addr;
            proxy_read_timeout 300s;
        }
    }

    # Ollama API proxy — port 4434
    server {
        listen 4434 ssl;
        server_name _;

        ssl_certificate     /etc/nginx/certs/openclaw.crt;
        ssl_certificate_key /etc/nginx/certs/openclaw.key;
        ssl_protocols       TLSv1.2 TLSv1.3;
        ssl_ciphers         HIGH:!aNULL:!MD5;

        auth_basic           "Ollama API";
        auth_basic_user_file /etc/nginx/.htpasswd.ollama;

        location / {
            proxy_pass         http://host-gateway:11434;
            proxy_http_version 1.1;
            proxy_set_header   Host $host;
            proxy_set_header   X-Real-IP $remote_addr;
            proxy_read_timeout 300s;
        }
    }
}
EOF
```

- [ ] **Step 2: Verify nginx.conf syntax (dry-run via Docker)**

```bash
docker run --rm -v "$(pwd)/openclaw/nginx/nginx.conf:/etc/nginx/nginx.conf:ro" nginx:alpine nginx -t 2>&1 | grep -E "syntax|test"
```

Expected: `nginx: configuration file /etc/nginx/nginx.conf test is successful`

> If it fails with SSL cert errors, that's expected at this stage — certs are generated in Task 5. The key check is no syntax errors about directives.

- [ ] **Step 3: Commit**

```bash
cd /media/soloway/workspace/Devel/Tools/ai
git add openclaw/nginx/nginx.conf
git commit -m "feat: add nginx config with TLS proxy for OpenClaw (4433) and Ollama (4434)"
```

---

## Task 4: Write docker-compose.yml

**Files:**
- Create: `openclaw/docker-compose.yml`

- [ ] **Step 1: Write docker-compose.yml**

```bash
cat > openclaw/docker-compose.yml << 'EOF'
services:
  openclaw-gateway:
    image: ghcr.io/openclaw/openclaw:latest
    container_name: openclaw-gateway
    restart: unless-stopped
    env_file: .env
    environment:
      - OPENCLAW_CONFIG_PATH=/home/node/.openclaw/config/openclaw.json
      - OPENCLAW_STATE_DIR=/home/node/.openclaw
    volumes:
      - ./data/openclaw:/home/node/.openclaw
    networks:
      - openclaw_net
    expose:
      - "18789"
      - "18790"
    command: gateway --bind lan --port 18789
    security_opt:
      - no-new-privileges:true
    extra_hosts:
      - "host-gateway:host-gateway"
    healthcheck:
      test: ["CMD", "node", "-e", "fetch('http://127.0.0.1:18789/healthz').then(r=>process.exit(r.ok?0:1))"]
      interval: 30s
      timeout: 5s
      retries: 3

  openclaw-cli:
    image: ghcr.io/openclaw/openclaw:latest
    container_name: openclaw-cli
    env_file: .env
    environment:
      - OPENCLAW_CONFIG_PATH=/home/node/.openclaw/config/openclaw.json
      - OPENCLAW_STATE_DIR=/home/node/.openclaw
    volumes:
      - ./data/openclaw:/home/node/.openclaw
    network_mode: "service:openclaw-gateway"
    depends_on:
      - openclaw-gateway
    stdin_open: true
    tty: true
    cap_drop:
      - NET_RAW
      - NET_ADMIN
    security_opt:
      - no-new-privileges:true
    profiles:
      - cli
    extra_hosts:
      - "host-gateway:host-gateway"

  nginx:
    image: nginx:alpine
    container_name: openclaw-nginx
    restart: unless-stopped
    ports:
      - "80:80"
      - "4433:4433"
      - "4434:4434"
    volumes:
      - ./nginx/nginx.conf:/etc/nginx/nginx.conf:ro
      - ./nginx/certs:/etc/nginx/certs:ro
      - ./nginx/.htpasswd:/etc/nginx/.htpasswd:ro
      - ./nginx/.htpasswd.ollama:/etc/nginx/.htpasswd.ollama:ro
    networks:
      - openclaw_net
    depends_on:
      - openclaw-gateway
    security_opt:
      - no-new-privileges:true
    extra_hosts:
      - "host-gateway:host-gateway"

networks:
  openclaw_net:
    driver: bridge
EOF
```

- [ ] **Step 2: Validate compose file**

```bash
cd openclaw && docker compose config --quiet && echo "Compose file valid" && cd ..
```

Expected: `Compose file valid`

- [ ] **Step 3: Commit**

```bash
cd /media/soloway/workspace/Devel/Tools/ai
git add openclaw/docker-compose.yml
git commit -m "feat: add docker-compose with openclaw-gateway, openclaw-cli, nginx"
```

---

## Task 5: Write setup.sh (One-Time Setup)

**Files:**
- Create: `openclaw/scripts/setup.sh`

- [ ] **Step 1: Write setup.sh**

```bash
cat > openclaw/scripts/setup.sh << 'SCRIPT'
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

echo "Generating cert for: $CERT_HOSTS"
cd nginx/certs
# shellcheck disable=SC2086
mkcert $CERT_HOSTS
# mkcert names output as first-host+...+last-host.pem
GENERATED_CERT=$(ls -1 *.pem 2>/dev/null | grep -v key | head -1)
GENERATED_KEY=$(ls -1 *-key.pem 2>/dev/null | head -1)
mv "$GENERATED_CERT" openclaw.crt
mv "$GENERATED_KEY" openclaw.key
chmod 600 openclaw.key
cd "$PROJECT_DIR"

# --- htpasswd ---
echo ""
echo "[3/7] Creating Basic Auth credentials..."
if ! command -v htpasswd &>/dev/null; then
  sudo apt-get install -y apache2-utils
fi

echo ""
echo ">>> Set password for OpenClaw web UI (https://192.168.1.11:4433):"
read -rp "Username: " OPENCLAW_USER
htpasswd -cB nginx/.htpasswd "$OPENCLAW_USER"
chmod 600 nginx/.htpasswd

echo ""
echo ">>> Set password for Ollama API (https://192.168.1.11:4434):"
read -rp "Username: " OLLAMA_USER
htpasswd -cB nginx/.htpasswd.ollama "$OLLAMA_USER"
chmod 600 nginx/.htpasswd.ollama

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
chmod 700 data/openclaw/credentials 2>/dev/null || true
mkdir -p data/openclaw/credentials
chmod 700 data/openclaw/credentials

# --- Ollama binding ---
echo ""
echo "[6/7] Ensuring Ollama listens on all interfaces for Docker access..."
if grep -q "OLLAMA_HOST" /etc/systemd/system/ollama.service 2>/dev/null; then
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

# --- Pull image and start ---
echo ""
echo "=== Pulling OpenClaw image ==="
docker pull ghcr.io/openclaw/openclaw:latest

echo ""
echo "=== Starting services ==="
docker compose up -d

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
echo "  1. Run WhatsApp login:  docker compose run --rm -it openclaw-cli openclaw channels login --channel whatsapp"
echo "  2. Set up Discord bot:  see docs/superpowers/plans/2026-04-23-openclaw-implementation.md Task 9"
echo "  3. Verify gateway:      curl -k -u <user>:<pass> https://192.168.1.11:4433/healthz"
SCRIPT
chmod +x openclaw/scripts/setup.sh
```

- [ ] **Step 2: Commit**

```bash
cd /media/soloway/workspace/Devel/Tools/ai
git add openclaw/scripts/setup.sh
git commit -m "feat: add one-time setup.sh (Tailscale, mkcert, htpasswd, ufw, docker compose)"
```

---

## Task 6: Write update.sh

**Files:**
- Create: `openclaw/scripts/update.sh`

- [ ] **Step 1: Write update.sh**

```bash
cat > openclaw/scripts/update.sh << 'SCRIPT'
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
SCRIPT
chmod +x openclaw/scripts/update.sh
```

- [ ] **Step 2: Commit**

```bash
cd /media/soloway/workspace/Devel/Tools/ai
git add openclaw/scripts/update.sh
git commit -m "feat: add update.sh for pulling latest openclaw image"
```

---

## Task 7: Run Setup and Verify Services Start

- [ ] **Step 1: Check what Ollama models you have available**

```bash
ollama list
```

Note the model name shown. If none, pull one:
```bash
ollama pull llama3.3
```

If you have a different model (e.g. `llama3.2`, `mistral`, `qwen2.5`), edit `openclaw/data/openclaw/config/openclaw.json` and change `"primary": "ollama/llama3.3"` to match your model name exactly.

- [ ] **Step 2: Run setup.sh**

```bash
cd /media/soloway/workspace/Devel/Tools/ai/openclaw
bash scripts/setup.sh
```

Follow the interactive prompts:
- Tailscale auth in browser (if first time)
- OpenClaw web UI username + password
- Ollama API username + password
- Anthropic API key
- Discord bot token (can skip for now, add later in `.env`)

- [ ] **Step 3: Verify all containers are running**

```bash
docker compose -f /media/soloway/workspace/Devel/Tools/ai/openclaw/docker-compose.yml ps
```

Expected: All three services (`openclaw-gateway`, `openclaw-nginx`) show status `running` or `healthy`. `openclaw-cli` only starts with the `cli` profile so it will not appear here.

- [ ] **Step 4: Verify OpenClaw gateway health**

```bash
# Get your OpenClaw username from nginx/.htpasswd setup
docker compose -f /media/soloway/workspace/Devel/Tools/ai/openclaw/docker-compose.yml \
  exec nginx curl -sk -u <your-user>:<your-pass> https://localhost:4433/healthz
```

Expected: HTTP 200 response or `{"status":"ok"}` equivalent.

- [ ] **Step 5: Verify Ollama proxy**

```bash
curl -sk -u <ollama-user>:<ollama-pass> https://192.168.1.11:4434/api/tags | python3 -m json.tool | head -20
```

Expected: JSON list of Ollama models.

- [ ] **Step 6: Verify port 80 redirect**

```bash
curl -v http://192.168.1.11/ 2>&1 | grep "Location:"
```

Expected: `Location: https://192.168.1.11:4433/`

- [ ] **Step 7: Check gateway logs if anything is wrong**

```bash
docker compose -f /media/soloway/workspace/Devel/Tools/ai/openclaw/docker-compose.yml logs --tail=50 openclaw-gateway
```

---

## Task 8: WhatsApp Login (Baileys QR Scan)

- [ ] **Step 1: Trigger WhatsApp login via exec into gateway**

```bash
docker exec -it openclaw-gateway openclaw channels login --channel whatsapp
```

A QR code will appear in the terminal.

- [ ] **Step 2: Scan the QR code with your phone**

On your phone:
1. Open WhatsApp → tap the three dots (⋮) → **Linked Devices**
2. Tap **Link a Device**
3. Scan the QR code shown in the terminal

The terminal will confirm: `WhatsApp account linked successfully` (or similar).

- [ ] **Step 3: Verify session was persisted**

```bash
ls -la /media/soloway/workspace/Devel/Tools/ai/openclaw/data/openclaw/credentials/
```

Expected: a `whatsapp/` subdirectory with `creds.json` inside.

- [ ] **Step 4: Restart gateway to load WhatsApp session**

```bash
cd /media/soloway/workspace/Devel/Tools/ai/openclaw
docker compose restart openclaw-gateway
```

- [ ] **Step 5: Verify WhatsApp is connected**

```bash
docker compose logs --tail=30 openclaw-gateway 2>&1 | grep -i whatsapp
```

Expected: log lines showing WhatsApp socket connected / ready.

- [ ] **Step 6: Test — send yourself a message on WhatsApp**

Send a message from your own phone to the linked WhatsApp account. OpenClaw should respond via the linked account.

---

## Task 9: Discord Bot Setup and Pairing

- [ ] **Step 1: Create Discord Application and Bot**

1. Go to https://discord.com/developers/applications
2. Click **New Application** → name it "OpenClaw"
3. Go to **Bot** section → click **Reset Token** → copy the token
4. Enable these **Privileged Gateway Intents**:
   - ✅ Message Content Intent
   - ✅ Server Members Intent
5. Go to **OAuth2 → URL Generator**:
   - Scopes: `bot`, `applications.commands`
   - Bot Permissions: View Channels, Send Messages, Read Message History, Embed Links, Attach Files
6. Copy the generated invite URL → open it in browser → add bot to your Discord server

- [ ] **Step 2: Collect IDs (enable Developer Mode in Discord)**

In Discord app: **User Settings → Advanced → Developer Mode: ON**

Then:
- Right-click your server icon → **Copy Server ID** → note as `GUILD_ID`
- Right-click your own avatar → **Copy User ID** → note as `USER_ID`

- [ ] **Step 3: Update .env with Discord token**

```bash
# Edit /media/soloway/workspace/Devel/Tools/ai/openclaw/.env
# Replace or confirm DISCORD_BOT_TOKEN=<your-token-from-step-1>
nano /media/soloway/workspace/Devel/Tools/ai/openclaw/.env
```

- [ ] **Step 4: Update openclaw.json with guild and user IDs**

Edit `openclaw/data/openclaw/config/openclaw.json` — replace `GUILD_ID` and `USER_ID` with real values:

```json
{
  "models": {
    "providers": {
      "ollama": {
        "baseUrl": "http://host-gateway:11434",
        "apiKey": "ollama-local"
      }
    }
  },
  "agents": {
    "defaults": {
      "model": {
        "primary": "ollama/llama3.3",
        "fallbacks": ["anthropic/claude-sonnet-4-6"]
      }
    }
  },
  "channels": {
    "whatsapp": {
      "dmPolicy": "pairing",
      "groupPolicy": "disabled"
    },
    "discord": {
      "enabled": true,
      "token": {
        "source": "env",
        "provider": "default",
        "id": "DISCORD_BOT_TOKEN"
      },
      "dmPolicy": "pairing",
      "groupPolicy": "allowlist",
      "allowBots": false,
      "historyLimit": 20,
      "dmHistoryLimit": 50,
      "guilds": {
        "<GUILD_ID>": {
          "requireMention": false,
          "users": ["<USER_ID>"]
        }
      }
    }
  }
}
```

- [ ] **Step 5: Restart gateway to load Discord config**

```bash
cd /media/soloway/workspace/Devel/Tools/ai/openclaw
docker compose restart openclaw-gateway
sleep 5
docker compose logs --tail=20 openclaw-gateway | grep -i discord
```

Expected: log lines showing Discord bot connected / ready.

- [ ] **Step 6: Pair via Discord DM**

1. In Discord, send a DM to your bot (e.g., type `hello`)
2. The bot replies with a pairing code

Approve the pairing via exec into the gateway:

```bash
docker exec -it openclaw-gateway openclaw pairing list discord
docker exec -it openclaw-gateway openclaw pairing approve discord <CODE>
```

- [ ] **Step 7: Test Discord integration**

Send a DM to your bot in Discord. It should respond using Ollama (or Claude fallback).

---

## Task 10: Verify Tailscale External Access

- [ ] **Step 1: Get your Tailscale IP and hostname**

```bash
tailscale ip -4
tailscale status | head -5
```

Note the `100.x.x.x` IP.

- [ ] **Step 2: From a different device on Tailscale (phone, laptop)**

Install the Tailscale app on your device (same account) and test:

```
https://100.x.x.x:4433
```

The browser will show a cert warning because the mkcert root CA isn't trusted on that device. To fix it:

- [ ] **Step 3: Trust mkcert CA on each device (optional but recommended)**

```bash
# Get the CA cert path on the host
mkcert -CAROOT
```

Copy `rootCA.pem` from that directory to each device and install it:
- **Android**: Settings → Security → Install a certificate → CA certificate
- **iOS**: Airdrop `rootCA.pem` → Settings → General → VPN & Device Management → trust
- **Linux**: `sudo cp rootCA.pem /usr/local/share/ca-certificates/mkcert-openclaw.crt && sudo update-ca-certificates`
- **Windows**: Double-click `rootCA.pem` → Install → Trusted Root CAs

- [ ] **Step 4: Verify HTTPS with no cert warning from remote device**

From a Tailscale-enrolled device, open `https://<tailscale-ip>:4433` — should load OpenClaw web UI with auth prompt and no cert warning.

- [ ] **Step 5: Verify Ollama from remote device**

```bash
curl -sk -u <ollama-user>:<ollama-pass> https://<tailscale-ip>:4434/api/tags
```

Expected: JSON list of models.

---

## Task 11: Final Checks and Hardening Verification

- [ ] **Step 1: Verify direct Ollama port is blocked**

```bash
curl --connect-timeout 3 http://192.168.1.11:11434/api/tags 2>&1
```

Expected: `Connection refused` or timeout — Ollama is NOT directly accessible.

- [ ] **Step 2: Verify .env permissions**

```bash
stat -c "%a %n" \
  /media/soloway/workspace/Devel/Tools/ai/openclaw/.env \
  /media/soloway/workspace/Devel/Tools/ai/openclaw/nginx/.htpasswd \
  /media/soloway/workspace/Devel/Tools/ai/openclaw/nginx/.htpasswd.ollama \
  /media/soloway/workspace/Devel/Tools/ai/openclaw/nginx/certs/openclaw.key
```

Expected: all show `600 <filename>`.

- [ ] **Step 3: Verify containers run as non-root**

```bash
docker compose -f /media/soloway/workspace/Devel/Tools/ai/openclaw/docker-compose.yml \
  exec openclaw-gateway whoami
```

Expected: `node` (not `root`). If the image uses a different user, this step is informational — non-root is what matters.

- [ ] **Step 4: Verify auto-restart works**

```bash
docker restart openclaw-gateway
sleep 10
docker compose -f /media/soloway/workspace/Devel/Tools/ai/openclaw/docker-compose.yml ps openclaw-gateway
```

Expected: `running` status.

- [ ] **Step 5: Final commit — lock in working state**

```bash
cd /media/soloway/workspace/Devel/Tools/ai
git add -A
git status  # verify no .env or certs are staged
git commit -m "feat: openclaw fully deployed — gateway + nginx + WhatsApp + Discord + Tailscale"
```

---

## Troubleshooting Reference

| Symptom | Check |
|---------|-------|
| nginx 502 Bad Gateway | `docker compose logs openclaw-gateway` — is the gateway up? |
| WhatsApp QR expired | Delete `data/openclaw/credentials/whatsapp/`, restart, re-scan |
| Discord bot offline | Check `DISCORD_BOT_TOKEN` in `.env`, restart gateway |
| Ollama connection refused from container | Check `ollama status`, verify `OLLAMA_HOST=0.0.0.0:11434` in systemd override |
| TLS cert warning on remote device | Install `mkcert` root CA on that device (Task 10, Step 3) |
| Port 4433 unreachable via Tailscale | `sudo ufw status` — check tailscale0 rules; `tailscale status` |
| OpenClaw uses wrong model | Edit `openclaw.json` `primary` field to match `ollama list` output |
