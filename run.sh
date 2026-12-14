#!/bin/bash
# SendPower - Campaign Trigger
# This script is a client for the deployed SendPower application.

set -e # Exit on any error

# --- Configuration ---
APP_DIR="/opt/turnkey-mailer"
VENV_PYTHON="$APP_DIR/venv/bin/python"

# --- Pre-flight Checks ---
echo "[INFO] Checking for SendPower deployment..."
if [ ! -d "$APP_DIR" ] || [ ! -f "$VENV_PYTHON" ]; then
    echo "[ERROR] SendPower is not deployed or the virtual environment is missing."
    echo "[ERROR] Please run the deploy.sh script from your repository first."
    exit 1
fi

# Change to the application directory
cd $APP_DIR

# --- Display Header ---
$VENV_PYTHON core_engine/branding.py

echo "[START] Initiating the SendPower Engine..."

# --- Start Control Plane & Worker in Background ---
echo "[1/3] Launching SendPower Control Plane..."
$VENV_PYTHON core_engine/control_plane.py &
CONTROL_PLANE_PID=$!

echo "[2/3] Launching SendPower Delivery Worker..."
$VENV_PYTHON core_engine/sender_worker.py &
SENDER_WORKER_PID=$!

# Give the services a moment to start
sleep 3

# --- Trigger Campaign via API ---
echo "[3/3] Triggering campaign via API..."
curl -s -X POST http://localhost:5000/send

# --- Shutdown ---
echo "[INFO] Shutting down services..."
kill $SENDER_WORKER_PID
kill $CONTROL_PLANE_PID
echo "[DONE] Sending operation concluded."