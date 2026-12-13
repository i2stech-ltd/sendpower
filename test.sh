#!/bin/bash
# SendPower - Test Email Sender

set -e # Exit on any error

# --- Activate Virtual Environment ---
if [ -f "venv/bin/activate" ]; then
    source venv/bin/activate
else
    echo "[WARN] Virtual environment not found. Running with system Python."
fi

# --- Check for Python --- 
if ! command -v python3 &> /dev/null
then
    echo "[ERROR] python3 could not be found. Please install Python 3."
    exit 1
fi

# --- Run the Test Sender ---
if [ -f "body.html" ]; then
    BODY_FILE="body.html"
elif [ -f "body.txt" ]; then
    BODY_FILE="body.txt"
else
    echo "Error: Neither body.html nor body.txt found."
    exit 1
fi

python3 engine/control_plane.py --recipients "$TEST_EMAIL_RECIPIENTS" --subject "Test Email" --body "$BODY_FILE" --sender "$SENDER_EMAIL" --name "$SENDER_NAME" $DRY_RUN_FLAG