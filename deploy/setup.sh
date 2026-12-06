#!/usr/bin/env bash
# Sets up DataPoint on a fresh Ubuntu/Debian VM (e.g. Google Cloud e2-micro).
# Run from inside the cloned repo:  bash deploy/setup.sh
# Before starting the bot, upload .env and settings.json into this folder.
set -euo pipefail

BOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SERVICE=/etc/systemd/system/datapoint.service

echo "==> Installing system packages"
sudo apt-get update -y
sudo apt-get install -y python3-venv git

# e2-micro has 1 GB RAM; a swap file prevents out-of-memory kills during pip installs.
if [ ! -f /swapfile ]; then
    echo "==> Adding 1 GB swap"
    sudo fallocate -l 1G /swapfile
    sudo chmod 600 /swapfile
    sudo mkswap /swapfile
    sudo swapon /swapfile
    echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab > /dev/null
fi

echo "==> Creating virtualenv and installing requirements"
python3 -m venv "$BOT_DIR/venv"
"$BOT_DIR/venv/bin/pip" install --upgrade pip
"$BOT_DIR/venv/bin/pip" install -r "$BOT_DIR/requirements.txt"

echo "==> Installing systemd service"
sudo tee "$SERVICE" > /dev/null <<EOF
[Unit]
Description=DataPoint Discord bot
After=network-online.target
Wants=network-online.target

[Service]
User=$USER
WorkingDirectory=$BOT_DIR
ExecStart=$BOT_DIR/venv/bin/python main.py
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable datapoint

missing=()
[ -f "$BOT_DIR/.env" ] || missing+=(".env")
[ -f "$BOT_DIR/settings.json" ] || missing+=("settings.json")

if [ ${#missing[@]} -gt 0 ]; then
    echo
    echo "Setup done, but the bot was NOT started. Missing: ${missing[*]}"
    echo "Upload them into $BOT_DIR, then run:  sudo systemctl start datapoint"
else
    sudo systemctl restart datapoint
    echo
    echo "Bot started. Live logs:  journalctl -u datapoint -f"
fi
