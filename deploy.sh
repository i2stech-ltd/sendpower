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
echo "[INFO] [3.1/3.4] Syncing application code..."
rsync -av --delete --exclude='.git' ./ /root/sendpower/

echo "[INFO] [3.2/3.4] Deploying KumoMTA policy..."
sudo mkdir -p /opt/kumomta/etc/policy
sudo cp /root/sendpower/kumo_policy/init.lua /opt/kumomta/etc/policy/init.lua

echo "[INFO] [3.3/3.4] Starting and enabling KumoMTA service..."
sudo systemctl enable --now kumomta

echo "[INFO] [3.4/3.4] Starting SendPower application service..."
sudo cp /root/sendpower/sendpower.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now sendpower.service

echo "[SUCCESS] Deployment is complete. SendPower is running with KumoMTA."

echo "[COMPLETE] Initial infrastructure migration to KumoMTA is complete."
echo "[NEXT] Next steps are to implement the Lua policy and update the Python worker."