# SendPower - Delivery Plane Worker
# This worker listens to the Redis queue and sends emails via Postfix.

import redis
import json
import smtplib
from email.mime.text import MIMEText
import time

# --- Connect to Redis ---
r = redis.Redis(decode_responses=True)
print("[DELIVERY PLANE] Worker started. Waiting for jobs...")

def send_email(recipient, sender, subject, body):
    """Sends an email using the local Postfix MTA."""
    msg = MIMEText(body)
    msg['Subject'] = subject
    msg['From'] = sender
    msg['To'] = recipient

    try:
        with smtplib.SMTP('localhost') as s:
            s.send_message(msg)
        print(f"[DELIVERY PLANE] Sent email to {recipient}")
    except Exception as e:
        print(f"[DELIVERY PLANE] FAILED to send to {recipient}: {e}")

# --- Main Worker Loop ---
while True:
    try:
        # Block and wait for a job from the queue
        # The '0' means it will wait indefinitely
        source, job_json = r.brpop('send_queue', 0)
        
        job = json.loads(job_json)
        
        recipient = job.get('recipient')
        sender = job.get('sender')
        subject = job.get('subject')
        body = job.get('body')

        if all([recipient, sender, subject, body]):
            send_email(recipient, sender, subject, body)
        else:
            print(f"[DELIVERY PLANE] Invalid job received: {job}")

    except redis.exceptions.ConnectionError as e:
        print(f"[DELIVERY PLANE] Redis connection error: {e}. Retrying in 5 seconds...")
        time.sleep(5)
    except Exception as e:
        print(f"[DELIVERY PLANE] An unexpected error occurred: {e}")
        # Add a small delay to prevent rapid-fire error loops
        time.sleep(1)