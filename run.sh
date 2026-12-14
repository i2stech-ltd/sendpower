#!/bin/bash
# SendPower - Campaign Trigger
# This script is a client for the deployed SendPower application.

set -e # Exit on any error

# --- Force script to run from its own directory ---
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# --- Configuration ---
VENV_PYTHON="$SCRIPT_DIR/venv/bin/python"
GUNICORN="$SCRIPT_DIR/venv/bin/gunicorn"
CONTROL_PLANE_PID_FILE="/tmp/sendpower_control_plane.pid"
SENDER_WORKER_PID_FILE="/tmp/sendpower_sender_worker.pid"

# --- Cleanup Function ---
cleanup() {
    echo "[INFO] Shutting down services..."
    
    if [ -f "$CONTROL_PLANE_PID_FILE" ]; then
        kill $(cat "$CONTROL_PLANE_PID_FILE") 2>/dev/null || echo "Control plane already stopped."
        rm -f "$CONTROL_PLANE_PID_FILE"
    fi

    if [ -f "$SENDER_WORKER_PID_FILE" ]; then
        kill $(cat "$SENDER_WORKER_PID_FILE") 2>/dev/null || echo "Sender worker already stopped."
        rm -f "$SENDER_WORKER_PID_FILE"
    fi

    echo "[DONE] Sending operation concluded."
}

# Trap exit signals to ensure cleanup runs
trap cleanup EXIT

# --- Pre-flight Checks ---
echo "[INFO] Checking for SendPower deployment at $SCRIPT_DIR..."
if [ ! -f "$VENV_PYTHON" ] || [ ! -f "$GUNICORN" ]; then
    echo "[ERROR] Python virtual environment or Gunicorn not found."
    echo "[ERROR] Please ensure the deployment was successful."
    exit 1
fi

# --- Display Header ---
$VENV_PYTHON core_engine/branding.py

echo "[START] Initiating the SendPower Engine..."

# --- Start Control Plane & Worker in Background ---
echo "[1/3] Launching SendPower Control Plane with Gunicorn..."
$GUNICORN --bind 0.0.0.0:5000 --pid "$CONTROL_PLANE_PID_FILE" --daemon core_engine.control_plane:app

echo "[2/3] Launching SendPower Delivery Worker..."
$VENV_PYTHON core_engine/sender_worker.py &
echo $! > "$SENDER_WORKER_PID_FILE"

# Give the services a moment to start
sleep 5

# --- Trigger Campaign via API ---
echo "[3/3] Triggering campaign via API..."
curl -s -X POST http://localhost:5000/send