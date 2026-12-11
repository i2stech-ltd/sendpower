#!/bin/bash

# This script automates the entire operational sequence after the initial installation.
# It ensures that all steps are executed in the correct order.

set -e # Exit immediately if a command exits with a non-zero status.

# Get the directory where the script is located to ensure paths are correct
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
cd "$SCRIPT_DIR"

echo "[MASTER] Starting the automated execution sequence..."

echo "
[STEP 1/3] Running DKIM Key Generation..."
python3 engine/dkim_key_gen.py

echo "
[STEP 2/3] Running Cloudflare DNS Provisioning..."
python3 engine/cf_provisioner.py

echo "
[STEP 3/3] Starting the Sender Worker..."
python3 engine/sender_worker.py

echo "
[SUCCESS] All operations completed."