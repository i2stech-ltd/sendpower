#!/bin/bash
# SendPower SOTA Deployment Script (KumoMTA Edition)
# This script is designed to be run on a fresh Ubuntu 22.04 LTS server.

set -e

echo "[INFO] [PHASE 1/3] Decommissioning Legacy MTA (Postfix)..."
if dpkg -l | grep -q postfix; then
    echo "[INFO] Postfix found. Stopping, disabling, and purging..."
    sudo systemctl stop postfix
    sudo systemctl disable postfix
    sudo apt-get purge -y postfix
    sudo apt-get autoremove -y
    echo "[SUCCESS] Postfix has been purged from the system."
else
    echo "[INFO] Postfix not found. Skipping."
fi

echo "[INFO] [PHASE 2/3] Installing Modern MTA (KumoMTA)..."
echo "[INFO] [2.1/2.5] Installing prerequisites..."
sudo apt-get update
sudo apt-get install -y curl gnupg ca-certificates

echo "[INFO] [2.2/2.5] Adding KumoMTA repository GPG key..."
curl -fsSL https://openrepo.kumomta.com/kumomta-ubuntu-22/public.gpg | sudo gpg --yes --dearmor -o /usr/share/keyrings/kumomta.gpg
sudo chmod 644 /usr/share/keyrings/kumomta.gpg

echo "[INFO] [2.3/2.5] Adding KumoMTA repository to sources..."
curl -fsSL https://openrepo.kumomta.com/files/kumomta-ubuntu22.list | sudo tee /etc/apt/sources.list.d/kumomta.list > /dev/null

echo "[INFO] [2.4/2.5] Updating package list with new repository..."
sudo apt-get update

echo "[INFO] [2.5/2.5] Installing KumoMTA..."
sudo apt-get install -y kumomta
echo "[SUCCESS] KumoMTA has been installed."

echo "[INFO] [PHASE 3/3] Deploying SendPower Application & SOTA Configuration..."
echo "[TODO] This phase will involve:"
echo "[TODO] 1. Syncing the latest application code from GitHub."
echo "[TODO] 2. Installing Python dependencies."
echo "[TODO] 3. Deploying custom Lua policy scripts to /opt/kumomta/etc/policy/."
echo "[TODO] 4. Starting and enabling the KumoMTA service."

echo "[COMPLETE] Initial infrastructure migration to KumoMTA is complete."
echo "[NEXT] Next steps are to implement the Lua policy and update the Python worker."