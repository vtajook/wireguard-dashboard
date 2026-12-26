#!/usr/bin/env bash
# WireGuard Dashboard — one-shot installer (Ubuntu / Debian, run as root)
#
#   bash <(curl -fsSL https://raw.githubusercontent.com/vtajook/wireguard-dashboard/main/install.sh)
#
# Options (environment variables):
#   PANEL_PORT=5081      port of the web panel (HTTP; turn on HTTPS later in Settings)
#   PANEL_DIR=/opt/WG_Panel
#   BRANCH=main
#
# A fresh install: installs packages, clones the panel, creates the Python
# venv, writes .env (random keys), instance/runtime.json and the wg-panel
# systemd service, enables IP forwarding and starts the panel.
# Running it again on an existing install only updates the code and
# dependencies and restarts the panel; .env, the database and WireGuard
# configs are kept. (Normal updates: Update Center inside the panel.)
set -euo pipefail

REPO_URL="https://github.com/vtajook/wireguard-dashboard.git"
PANEL_DIR="${PANEL_DIR:-/opt/WG_Panel}"
PANEL_PORT="${PANEL_PORT:-5081}"
BRANCH="${BRANCH:-main}"
SERVICE=wg-panel

green() { printf '\033[1;32m%s\033[0m\n' "$*"; }
yellow() { printf '\033[1;33m%s\033[0m\n' "$*"; }
red() { printf '\033[1;31m%s\033[0m\n' "$*" >&2; }

[ "$(id -u)" -eq 0 ] || { red "Run as root (sudo -i)."; exit 1; }
command -v apt-get >/dev/null || { red "Only Ubuntu / Debian (apt) is supported."; exit 1; }
case "$PANEL_PORT" in ''|*[!0-9]*) red "PANEL_PORT must be a number"; exit 1;; esac

# Menu: panel or node. `install.sh node [PANEL_IP]` skips the menu.
NODE_SH="https://raw.githubusercontent.com/vtajook/wireguard-dashboard/${BRANCH}/agent/node.sh"
MODE="${1:-}"
if [ -z "$MODE" ] && [ -t 0 ]; then
  echo
  green "WireGuard Dashboard installer"
  echo "  1) Install / update the panel (main server)"
  echo "  2) Install a node (this server becomes a node of your panel)"
  echo "  3) Node menu (status, update, backup, uninstall)"
  echo "  0) Exit"
  read -r -p "Select [1]: " MODE
  MODE="${MODE:-1}"
fi
case "$MODE" in
  0) exit 0 ;;
  2|node)
    PANEL_IP="${2:-}"
    if [ -z "$PANEL_IP" ] && [ -t 0 ]; then
      read -r -p "Main panel server IP (only it may reach the node; Enter to skip): " PANEL_IP
    fi
    ARGS=(--auto)
    [ -n "$PANEL_IP" ] && ARGS+=("--panel-ip=$PANEL_IP")
    green "==> Installing the node (automatic)"
    exec bash <(curl -fsSL "$NODE_SH") "${ARGS[@]}"
    ;;
  3|node-menu)
    exec bash <(curl -fsSL "$NODE_SH")
    ;;
  1|panel|"") ;;
  *) red "Unknown option: $MODE"; exit 1 ;;
esac

# Fresh install with a terminal: ask the few things that matter.
ASK=0
ADMIN_USER=""; ADMIN_PASS=""; DOMAIN="${DOMAIN:-}"
if [ ! -f "$PANEL_DIR/app.py" ] && [ -t 0 ]; then
  ASK=1
  echo
  green "Panel setup"
  read -r -p "Domain for HTTPS (e.g. panel.example.com; Enter = no domain, plain HTTP): " DOMAIN
  DOMAIN="$(printf '%s' "$DOMAIN" | tr -d '[:space:]')"
  DEF_PORT=5081; [ -n "$DOMAIN" ] && DEF_PORT=443
  while :; do
    read -r -p "Panel port [$DEF_PORT]: " PANEL_PORT
    PANEL_PORT="${PANEL_PORT:-$DEF_PORT}"
    case "$PANEL_PORT" in
      ''|*[!0-9]*) red "Port must be a number" ;;
      *) if [ "$PANEL_PORT" -ge 1 ] && [ "$PANEL_PORT" -le 65535 ]; then break; else red "Port 1-65535"; fi ;;
    esac
  done
  while :; do
    read -r -p "Admin username [admin]: " ADMIN_USER
    ADMIN_USER="${ADMIN_USER:-admin}"
    if printf '%s' "$ADMIN_USER" | grep -Eq '^[A-Za-z0-9_.@-]{2,64}$'; then break; fi
    red "Use letters, numbers, _ . @ - (2-64)"
  done
  while :; do
    read -r -s -p "Admin password (8+ characters): " ADMIN_PASS; echo
    [ "${#ADMIN_PASS}" -ge 8 ] || { red "At least 8 characters"; continue; }
    read -r -s -p "Repeat password: " P2; echo
    [ "$ADMIN_PASS" = "$P2" ] && break
    red "Passwords do not match"
  done
fi

green "==> Installing packages"
export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a
apt-get update -y
apt-get install -y git curl ca-certificates python3 python3-venv python3-pip \
  wireguard wireguard-tools iptables iproute2 sqlite3 ethtool rsync unzip

FRESH=0
if [ -f "$PANEL_DIR/app.py" ]; then
  green "==> Existing panel found in $PANEL_DIR — updating code"
  if [ -d "$PANEL_DIR/.git" ]; then
    # an older install may still point at another repository
    git -C "$PANEL_DIR" remote set-url origin "$REPO_URL" 2>/dev/null \
      || git -C "$PANEL_DIR" remote add origin "$REPO_URL"
    git -C "$PANEL_DIR" fetch --depth 1 origin "$BRANCH"
    git -C "$PANEL_DIR" reset --hard "origin/$BRANCH"
  else
    TMP="$(mktemp -d)"
    git clone --depth 1 -b "$BRANCH" "$REPO_URL" "$TMP/src"
    rsync -a \
      --exclude '.git/' --exclude 'venv/' --exclude '__pycache__/' --exclude 'instance/' \
      --exclude '.env' --exclude 'backups/' --exclude 'restore_snapshots/' \
      "$TMP/src/" "$PANEL_DIR/"
    rm -rf "$TMP"
  fi
else
  FRESH=1
  green "==> Downloading the panel into $PANEL_DIR"
  mkdir -p "$(dirname "$PANEL_DIR")"
  git clone --depth 1 -b "$BRANCH" "$REPO_URL" "$PANEL_DIR"
fi

cd "$PANEL_DIR"
mkdir -p instance /etc/wireguard
chmod 700 /etc/wireguard

green "==> Python environment"
[ -x venv/bin/python ] || python3 -m venv venv
venv/bin/pip install --upgrade pip wheel >/dev/null
venv/bin/pip install -r requirements.txt

if [ ! -f .env ]; then
  green "==> Writing .env (random keys)"
  SECRET=$(venv/bin/python -c 'import secrets;print(secrets.token_hex(32))')
  FERNET=$(venv/bin/python -c 'from cryptography.fernet import Fernet;print(Fernet.generate_key().decode())')
  APIKEY=$(venv/bin/python -c 'import secrets;print(secrets.token_urlsafe(32))')
  SETUP=$(venv/bin/python -c 'import secrets;print(secrets.token_urlsafe(12))')
  cat > .env <<EOF
FLASK_SECRET_KEY=$SECRET
FERNET_KEY=$FERNET
API_KEY=$APIKEY
DATABASE_URL=sqlite:///instance/wg_panel.db

LOG_LEVEL=INFO
SECURE_COOKIES=0
WIREGUARD_CONF_PATH=/etc/wireguard

# Live peer detection
WG_ONLINE_PROBE_FIRST=1
WG_ONLINE_HANDSHAKE_FALLBACK=0
WG_ONLINE_HANDSHAKE_WINDOW=45

SETUP_TOKEN=$SETUP
TG_HEARTBEAT_SEC=60
EOF
fi
chmod 600 .env

TLS_OK=0
if [ "$ASK" = 1 ] && [ -n "$DOMAIN" ]; then
  green "==> HTTPS certificate for $DOMAIN"
  apt-get install -y certbot >/dev/null 2>&1 || true
  if certbot certonly --standalone --non-interactive --agree-tos --register-unsafely-without-email \
       --preferred-challenges http -d "$DOMAIN"; then
    TLS_OK=1
    mkdir -p /etc/letsencrypt/renewal-hooks/deploy
    printf '#!/bin/sh\nsystemctl restart %s\n' "$SERVICE" > /etc/letsencrypt/renewal-hooks/deploy/wg-panel.sh
    chmod +x /etc/letsencrypt/renewal-hooks/deploy/wg-panel.sh
  else
    yellow "Could not get a certificate (the domain must point to this server and port 80 must be free)."
    yellow "The panel starts on plain HTTP; turn on HTTPS later in Settings -> Panel."
  fi
fi
if [ "$TLS_OK" = 1 ]; then
  printf '{"bind": "0.0.0.0:%s", "port": %s, "workers": 0, "threads": 4, "timeout": 60, "graceful_timeout": 30, "loglevel": "info"}\n' \
    "$PANEL_PORT" "$PANEL_PORT" > instance/runtime.json
  printf '{"tls_enabled": true, "domain": "%s", "http_port": %s, "https_port": %s, "force_https_redirect": false, "hsts": false, "tls_cert_path": "/etc/letsencrypt/live/%s/fullchain.pem", "tls_key_path": "/etc/letsencrypt/live/%s/privkey.pem"}\n' \
    "$DOMAIN" "$PANEL_PORT" "$PANEL_PORT" "$DOMAIN" "$DOMAIN" > instance/panel_settings.json
fi
if [ ! -f instance/runtime.json ]; then
  printf '{"bind": "0.0.0.0:%s", "port": %s, "workers": 0, "threads": 4, "timeout": 60, "graceful_timeout": 30, "loglevel": "info"}\n' \
    "$PANEL_PORT" "$PANEL_PORT" > instance/runtime.json
fi
if [ ! -f instance/panel_settings.json ]; then
  printf '{"tls_enabled": false, "domain": "", "http_port": %s, "https_port": 443, "force_https_redirect": false, "hsts": false, "tls_cert_path": "", "tls_key_path": ""}\n' \
    "$PANEL_PORT" > instance/panel_settings.json
fi

green "==> IP forwarding"
cat > /etc/sysctl.d/99-wg-panel.conf <<'EOF'
net.ipv4.ip_forward = 1
net.ipv6.conf.all.forwarding = 1
EOF
sysctl -q -p /etc/sysctl.d/99-wg-panel.conf || true
green "==> Network tuning (buffers, conntrack, RPS, BBR, log limits)"
bash "$PANEL_DIR/scripts/wg-net-tune.sh" || yellow "Network tuning reported a problem (the panel still works)."

if [ "$ASK" = 1 ]; then
  green "==> Creating the admin account"
  ADMIN_USER="$ADMIN_USER" ADMIN_PASS="$ADMIN_PASS" bash -c 'set -a; . ./.env; set +a; exec venv/bin/python -c "
import os, sys
sys.argv = [\"app.py\"]
from app import app, db
from models import AdminAccount
with app.app_context():
    db.create_all()
    u, p = os.environ[\"ADMIN_USER\"], os.environ[\"ADMIN_PASS\"]
    if AdminAccount.query.first() is None:
        db.session.add(AdminAccount(username=u, password_hash=AdminAccount.hash_pw(p)))
        db.session.commit()
        print(\"admin created\")
    else:
        print(\"an admin already exists; not changed\")
"' || yellow "Admin was not created; open /register to create it."
fi

green "==> systemd service ($SERVICE)"
cat > /etc/systemd/system/$SERVICE.service <<EOF
[Unit]
Description=WireGuard Dashboard (app.py launcher)
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
WorkingDirectory=$PANEL_DIR
EnvironmentFile=$PANEL_DIR/.env
ExecStart=$PANEL_DIR/venv/bin/python $PANEL_DIR/app.py
Restart=always
RestartSec=2
User=root
Group=root
LimitNOFILE=1048576

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable "$SERVICE" >/dev/null 2>&1 || true
systemctl restart "$SERVICE"

sleep 4
if systemctl is-active --quiet "$SERVICE"; then
  green "==> Panel is running"
else
  red "Panel did not start. Log: journalctl -u $SERVICE -n 50 --no-pager"
  exit 1
fi

IP=$(curl -fsS4 --max-time 5 https://api.ipify.org 2>/dev/null || hostname -I | awk '{print $1}')
PORT_NOW=$(venv/bin/python -c 'import json;r=json.load(open("instance/runtime.json"));print((r.get("bind") or "").rsplit(":",1)[-1] or r.get("port") or "")' 2>/dev/null || echo "$PANEL_PORT")
echo
if [ "$FRESH" = 1 ] && [ "$ASK" = 1 ]; then
  if [ "$TLS_OK" = 1 ]; then
    if [ "$PANEL_PORT" = 443 ]; then URL="https://$DOMAIN"; else URL="https://$DOMAIN:$PANEL_PORT"; fi
  else
    URL="http://$IP:$PORT_NOW"
  fi
  echo "=============================================================="
  green "Panel:    $URL"
  green "Username: $ADMIN_USER"
  echo "Then: create a WireGuard interface (Peers -> New interface) and set its"
  echo "client endpoint (Settings -> Interface -> Client endpoint host + Save endpoint)."
  echo "=============================================================="
elif [ "$FRESH" = 1 ]; then
  green "Open:   http://$IP:$PORT_NOW/register   (create the first admin)"
  yellow "Setup token (asked on the register page): $(grep '^SETUP_TOKEN=' .env | cut -d= -f2-)"
  echo "Then: create a WireGuard interface (Peers → New interface) and set its"
  echo "client endpoint (Settings → Interface → Client endpoint host + Save endpoint)."
  echo "HTTPS / domain: Settings → Panel."
else
  green "Updated. Panel: http://$IP:$PORT_NOW  (or your HTTPS domain)"
fi
