#!/bin/bash
# SendPower Professional Deployment Script
# This script prepares the server and deploys the application as a system service.

set -e # Exit immediately if a command exits with a non-zero status.
trap 'echo "[ERROR] An error occurred on line $LINENO. Aborting deployment." >&2' ERR

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
cd "$SCRIPT_DIR"

echo "[INFO] [1/9] Syncing with the latest code from GitHub..."
git fetch origin main
git reset --hard origin/main
echo "[INFO] Code is now up-to-date."

echo "[INFO] [2/9] Checking for config.env..."
if [[ ! -f ./config.env ]]; then
    echo "[FATAL] config.env not found. Please create it and fill in your values, then re-run this script."
    exit 1
fi

echo "[INFO] [3/9] Create runtime directories..."
mkdir -p "$SCRIPT_DIR/data" "$SCRIPT_DIR/logs" "$SCRIPT_DIR/templates"

echo "[INFO] [4/9] Creating Python virtual environment & installing dependencies..."
if [ ! -d "$SCRIPT_DIR/venv" ]; then
    python3 -m venv "$SCRIPT_DIR/venv"
    echo "Created Python virtual environment."
fi
"$SCRIPT_DIR/venv/bin/pip" install -r "$SCRIPT_DIR/requirements.txt"
echo "Dependencies are installed."

echo "[INFO] [5/9] Creating run script..."
cat > "$SCRIPT_DIR/run.sh" << 'RUN_EOL'
#!/bin/bash
cd "$( dirname "${BASH_SOURCE[0]}" )"
source venv/bin/activate
echo "[INFO] Starting SendPower application via Uvicorn..."
exec python3 -m uvicorn core_engine.control_plane:app --host 0.0.0.0 --port 80
RUN_EOL
chmod +x "$SCRIPT_DIR/run.sh"

echo "[INFO] [6/9] Creating systemd service file..."
cat > "$SCRIPT_DIR/sendpower.service" << 'SVC_EOL'
[Unit]
Description=SendPower Email Marketing Platform
After=network.target

[Service]
User=root
Group=root
WorkingDirectory=/root/sendpower
ExecStart=/bin/bash /root/sendpower/run.sh
Restart=always
RestartSec=5
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
SVC_EOL

echo "[INFO] [7/9] Installing systemd service..."
# Use cp and then rm to be safer than mv
cp "$SCRIPT_DIR/sendpower.service" /etc/systemd/system/sendpower.service
rm "$SCRIPT_DIR/sendpower.service"
chown root:root /etc/systemd/system/sendpower.service
chmod 644 /etc/systemd/system/sendpower.service

echo "[INFO] [8/9] Enabling and starting the service..."
systemctl daemon-reload
systemctl enable sendpower.service
systemctl restart sendpower.service

echo "[INFO] [9/9] DEPLOYMENT COMPLETE!"
echo "SendPower is now running as a background service."
echo "You can check its status with: systemctl status sendpower"
echo "You can view its real-time logs with: journalctl -u sendpower -f"