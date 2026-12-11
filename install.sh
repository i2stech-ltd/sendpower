#!/bin/bash
# This script automates the ENTIRE first-time setup process for SendPower.
# It installs dependencies, guides configuration, provisions the server, and sends a test email.

set -e # Exit immediately if a command exits with a non-zero status.

# Get the directory where the script is located to ensure paths are correct
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
cd "$SCRIPT_DIR"

echo "[SETUP 1/5] Installing project dependencies..."
python3 -m pip install --upgrade pip > /dev/null 2>&1
python3 -m pip install -r requirements.txt > /dev/null 2>&1
echo "          Dependencies installed successfully."

echo "
[SETUP 2/5] Checking for config.env file..."
if [ ! -f "config.env" ]; then
    echo "          [ACTION] config.env not found."
    echo "          Please copy config.example.env to config.env and fill it out with your details."
    exit 1
fi
echo "          Configuration file found."

echo "
[SETUP 3/5] Requesting destination for test email..."
read -p "          Please enter the email address to receive the confirmation email: " recipient_email

# Basic email validation
if [[ ! "$recipient_email" =~ ^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,4}$ ]]; then
    echo "          [ERROR] Invalid email address format. Please run the script again."
    exit 1
fi

echo "
[SETUP 4/5] Running Automated Provisioning Sequence..."

echo "          [SUB-STEP 1/2] Running DKIM Key Generation..."
python3 engine/dkim_key_gen.py

echo "          [SUB-STEP 2/2] Running Cloudflare DNS Provisioning..."
python3 engine/cf_provisioner.py

echo "
[SETUP 5/5] Sending Final Confirmation Email..."
python3 engine/send_test_email.py --recipient "$recipient_email"

echo "
[FIRST-TIME SETUP COMPLETE]"
echo "The system is now fully provisioned and has sent a test email to $recipient_email."
echo "For all future sending operations, simply use the command: bash run.sh"