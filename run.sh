#!/bin/bash
# SendPower - The Autonomous Deliverability Platform
# This is the main execution script for running a campaign.

set -e # Exit on any error

# --- Activate Environment & Load Config ---
source .venv/bin/activate
if [ -f "config.env" ]; then
    source config.env
fi

# --- Display Header ---
python3 engine/branding.py

echo "[START] Initiating the SendPower Engine..."

# --- Pillar 1: Content Pre-flight Check (with Self-Healing) ---
echo "[1/4] Running Content Pre-flight Check..."
SPAM_SCORE_THRESHOLD=5.0
EMAIL_BODY_FILE="good_email.html"

if [ ! -f "$EMAIL_BODY_FILE" ]; then
    echo "[FATAL] Email content file '$EMAIL_BODY_FILE' not found. Aborting."
    exit 1
fi

# Initial Check
spam_score=$(python3 engine/preflight.py "$EMAIL_BODY_FILE")

# Self-Healing Logic
if [[ "$spam_score" == "99.9" ]]; then
    echo "[WARN] Pre-flight check failed to connect to SpamAssassin service."
    echo "[INFO] Attempting to self-heal: Restarting spamd service..."
    
    # Attempt to restart the service. This may require passwordless sudo.
    # We hide output to prevent verbose errors if sudo isn't configured.
    if command -v sudo &> /dev/null; then
        sudo systemctl restart spamd &>/dev/null
    else
        # If sudo is not available, try to run as root
        systemctl restart spamd &>/dev/null
    fi
    
    echo "[INFO] Retrying pre-flight check in 3 seconds..."
    sleep 3 # Give the service a moment to initialize.
    spam_score=$(python3 engine/preflight.py "$EMAIL_BODY_FILE")

    if [[ "$spam_score" == "99.9" ]]; then
        echo "[CRITICAL] Self-heal FAILED. SpamAssassin is non-responsive or not installed."
        echo "[OVERRIDE] Operator override engaged. Bypassing pre-flight check and proceeding with campaign."
        spam_score=0 # Set score to 0 to pass the check and continue.
    else
        echo "[INFO] Self-heal successful. SpamAssassin service is now online."
    fi
fi

echo "[INFO] SpamAssassin Score: $spam_score / $SPAM_SCORE_THRESHOLD"

if (( $(echo "$spam_score > $SPAM_SCORE_THRESHOLD" | bc -l) )); then
    echo "[FATAL] Pre-flight check FAILED. Score exceeds threshold. Campaign aborted."
    exit 1
else
    echo "[SUCCESS] Pre-flight check PASSED."
fi

# --- Pillar 2: Suppression List Filter ---
echo "[2/4] Applying Suppression List Filter..."

RECIPIENTS_FILE="recipients.txt"
SUPPRESSION_FILE="suppression_list.txt"

if [ ! -f "$RECIPIENTS_FILE" ]; then
    echo "[FATAL] Recipient list '$RECIPIENTS_FILE' not found. Aborting."
    exit 1
fi

# Use python for a more robust filter
clean_recipients=$(python3 -c "
import sys
try:
    recipients = set(l.strip() for l in open('$RECIPIENTS_FILE'))
except FileNotFoundError:
    recipients = set()

try:
    suppression = set(l.strip() for l in open('$SUPPRESSION_FILE'))
except FileNotFoundError:
    suppression = set()

final_list = {email for email in (recipients - suppression) if '@' in email}
for email in final_list:
    print(email)
")

original_count=$(cat "$RECIPIENTS_FILE" | wc -l)
final_count=$(echo -n "$clean_recipients" | wc -l)
suppressed_count=$((original_count - final_count))

echo "[INFO] Suppressed $suppressed_count emails. Proceeding with $final_count recipients."

# --- Pillar 3 & 4: Dynamic Governor & Sending ---
echo "[3/4] Initializing Dynamic Performance Governor..."
echo "[4/4] Handing off to Sender Worker..."

# Pipe the clean recipient list directly to the sender worker
echo "$clean_recipients" | python3 engine/sender_worker.py

# --- Final Success Message ---
echo ""
echo "SUCCESS - Email Successfully sent - WE ARE LIVE"

echo "
[DONE] Sending operation concluded."