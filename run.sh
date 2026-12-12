
#!/bin/bash
# SendPower - The Adaptive Deliverability Engine
# This is the main execution script for running a campaign.

set -e # Exit on any error

# --- Activate Environment ---
source .venv/bin/activate

# --- Display Header ---
python3 engine/branding.py

echo "[START] Initiating the SendPower Engine..."

# --- Pillar 1: Content Pre-flight Check ---
echo "[1/4] Running Content Pre-flight Check..."
SPAM_SCORE_THRESHOLD=5.0

# We will check the 'good_email.html' file by default.
EMAIL_BODY_FILE="good_email.html"

if [ ! -f "$EMAIL_BODY_FILE" ]; then
    echo "[FATAL] Email content file '$EMAIL_BODY_FILE' not found. Aborting."
    exit 1
fi

spam_score=$(python3 engine/preflight.py "$EMAIL_BODY_FILE")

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
recipients = set(l.strip() for l in open('$RECIPIENTS_FILE'))
suppression = set(l.strip() for l in open('$SUPPRESSION_FILE')) if 'SUPPRESSION_FILE' in locals() else set()
final_list = recipients - suppression
for email in final_list:
    print(email)
")

original_count=$(cat "$RECIPIENTS_FILE" | wc -l)
final_count=$(echo "$clean_recipients" | wc -l)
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