#!/bin/bash
# SendPower - Campaign Trigger
# This script now acts as a client to the SendPower Control Plane.

set -e # Exit on any error

# --- Activate Environment & Load Config ---
source .venv/bin/activate
if [ -f "config.env" ]; then
    source config.env
fi

# --- Display Header ---
python3 engine/branding.py

echo "[START] Initiating the SendPower Engine..."

# --- Start Control Plane in Background ---
echo "[1/2] Launching SendPower Control Plane..."
python3 engine/control_plane.py &
CONTROL_PLANE_PID=$!

# Give the server a moment to start
sleep 3

# --- Trigger Campaign via API ---
echo "[2/2] Triggering campaign via API..."
curl -X POST http://localhost:5000/send

# --- Shutdown ---
kill $CONTROL_PLANE_PID
echo "[DONE] Sending operation concluded."