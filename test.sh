#!/bin/bash
# SendPower - Test Email Sender

set -e # Exit on any error

# --- Check for Python --- 
if ! command -v python3 &> /dev/null
then
    echo "[ERROR] python3 could not be found. Please install Python 3."
    exit 1
fi

# --- Run the Test Sender ---
python3 engine/test_sender.py "$@"