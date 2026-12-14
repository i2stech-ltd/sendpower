#!/bin/bash

# --- Self-Updating --- 
echo "[INFO] Fetching latest version from repository..."
git pull

# SendPower - Campaign Trigger
# This script now acts as a client to the SendPower Control Plane.

set -e # Exit on any error

# --- Install Dependencies ---
echo "[INFO] Installing/updating Python dependencies..."
pip install -r requirements.txt

# --- Activate Environment & Load Config ---


if [ -f "config.env" ]; then
    source config.env
fi

# --- Display Header ---
python3 engine/branding.py

echo "[START] Initiating the SendPower Engine..."

# --- Start Control Plane & Worker in Background ---
echo "[1/3] Launching SendPower Control Plane..."
python3 engine/control_plane.py &
CONTROL_PLANE_PID=$!

echo "[2/3] Launching SendPower Delivery Worker..."
python3 engine/sender_worker.py &
SENDER_WORKER_PID=$!

# Give the services a moment to start
sleep 3

# --- Trigger Campaign via API ---
echo "[3/3] Triggering campaign via API..."
curl -X POST http://localhost:5000/send

# --- Shutdown ---
kill $SENDER_WORKER_PID
kill $CONTROL_PLANE_PID
echo "[DONE] Sending operation concluded."