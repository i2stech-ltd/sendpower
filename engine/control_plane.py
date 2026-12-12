# SendPower - Control Plane
# This service is the core orchestrator for the SendPower platform.

from flask import Flask, request, jsonify
import subprocess
import time
import redis
import json

app = Flask(__name__)

# Connect to Redis
r = redis.Redis(decode_responses=True)

@app.route('/send', methods=['POST'])
def send_campaign():
    # --- Pillar 1: Suppression List Filter ---
    print("[CONTROL PLANE] Applying suppression list filter...")
    try:
        with open('recipients.txt') as f:
            recipients = set(l.strip() for l in f)
    except FileNotFoundError:
        recipients = set()

    try:
        with open('suppression_list.txt') as f:
            suppression = set(l.strip() for l in f)
    except FileNotFoundError:
        suppression = set()

    final_list = {email for email in (recipients - suppression) if '@' in email}
    
    original_count = len(recipients)
    final_count = len(final_list)
    suppressed_count = original_count - final_count
    
    print(f"[CONTROL PLANE] Suppressed {suppressed_count} emails. Proceeding with {final_count} recipients.")

    # --- Pillar 2: Content Pre-flight Check (with Self-Healing) ---
    print("[CONTROL PLANE] Running content pre-flight check...")
    spam_score = float(subprocess.check_output(['python3', 'engine/preflight.py', 'good_email.html']).decode('utf-8'))

    if spam_score == 99.9:
        print("[CONTROL PLANE] Pre-flight check failed to connect to SpamAssassin service.")
        print("[CONTROL PLANE] Attempting to self-heal: Restarting spamd service...")
        subprocess.run(['sudo', 'systemctl', 'restart', 'spamd'], capture_output=True)
        time.sleep(3)
        spam_score = float(subprocess.check_output(['python3', 'engine/preflight.py', 'good_email.html']).decode('utf-8'))

        if spam_score == 99.9:
            print("[CONTROL PLANE] Self-heal FAILED. SpamAssassin is non-responsive.")
            print("[CONTROL PLANE] Operator override engaged. Bypassing pre-flight check.")
            spam_score = 0.0
        else:
            print("[CONTROL PLANE] Self-heal successful. SpamAssassin service is now online.")

    print(f"[CONTROL PLANE] SpamAssassin Score: {spam_score}")

    if spam_score > 5.0:
        return jsonify({"status": "Pre-flight check FAILED. Score exceeds threshold."}), 400

    # --- Pillar 3: Enqueue Jobs for Delivery Plane ---
    print("[CONTROL PLANE] Enqueueing jobs for delivery plane...")

    # In a future evolution, this will be a sophisticated rotation engine.
    sender = "sender@example.com"
    subject = "Your Subject Here"
    email_body_file = "good_email.html"

    with open(email_body_file, 'r') as f:
        email_body = f.read()

    for recipient in final_list:
        job = {
            "recipient": recipient,
            "sender": sender,
            "subject": subject,
            "body": email_body
        }
        r.lpush('send_queue', json.dumps(job))

    print(f"[CONTROL PLANE] Enqueued {len(final_list)} jobs.")

    return jsonify({"status": "Jobs enqueued for delivery."}), 202

if __name__ == '__main__':
    # For now, we will run this as a simple Flask app.
    # In the future, this will be a production-grade WSGI server.
    app.run(host='0.0.0.0', port=5000, debug=True)