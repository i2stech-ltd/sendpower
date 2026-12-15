#!/bin/bash

# --- Configuration ---
# Get the directory where the script is located
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONTROL_PLANE_PID_FILE="$SCRIPT_DIR/gunicorn.pid"
VENV_ACTIVATOR="$SCRIPT_DIR/venv/bin/activate"

# --- Pre-flight Checks ---
echo "[INFO] Checking for SendPower deployment at $SCRIPT_DIR..."

if [ ! -f "$VENV_ACTIVATOR" ]; then
  echo "[ERROR] Virtual environment not found. Please run deploy.sh first."
  exit 1
fi

# --- Banner ---
echo ""
echo "The Adaptive Deliverability Engine: The Unfair Advantage for Your Inbox"
echo "A project by @i2sltd.tech & Mriridescent.africa"
echo ""

# --- Main Execution ---
echo "[START] Initiating the SendPower Engine..."

# Activate Virtual Environment
source "$VENV_ACTIVATOR"

# 1. Start Control Plane with Gunicorn using Uvicorn worker
echo "[1/3] Launching SendPower Control Plane with Gunicorn..."
gunicorn --bind 0.0.0.0:5000 --pid "$CONTROL_PLANE_PID_FILE" --daemon --workers 1 --worker-class uvicorn.workers.UvicornWorker core_engine.control_plane:app

# Give Gunicorn a moment to start
sleep 5

# 2. Trigger the campaign via API call
echo "[2/3] Triggering campaign via API..."
RESPONSE=$(curl -s -X POST http://127.0.0.1:5000/send)
echo "$RESPONSE"

# The sender worker is now started by the control plane in the background.
# We will monitor for its completion by checking if the gunicorn process is still running.
echo "[3/3] Email sending is running in the background. Monitoring..."

# Monitor Gunicorn process
while kill -0 $(cat "$CONTROL_PLANE_PID_FILE") 2>/dev/null; do
    sleep 5
done

echo "[INFO] Sending process appears to be complete."

# --- Shutdown ---
echo "[INFO] Shutting down services..."

if [ -f "$CONTROL_PLANE_PID_FILE" ]; then
    if kill -0 $(cat "$CONTROL_PLANE_PID_FILE") 2>/dev/null; then
        kill $(cat "$CONTROL_PLANE_PID_FILE")
    fi
    rm -f "$CONTROL_PLANE_PID_FILE"
fi

echo "[DONE] Sending operation concluded."