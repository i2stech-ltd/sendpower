
import os
import sys
import asyncio
import smtplib
import random
import time
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart
from dotenv import load_dotenv

# --- Load Configuration ---
load_dotenv(dotenv_path=os.path.join(os.path.dirname(__file__), '..', 'config.env'))

RECIPIENT_EMAIL = os.getenv('RECIPIENT_EMAIL')
SERVER_HOSTNAME = os.getenv('SERVER_HOSTNAME')

# --- Governor Settings ---
class Governor:
    def __init__(self):
        self.base_delay = 10  # seconds
        self.current_delay = self.base_delay
        self.success_count = 0
        self.failure_count = 0
        self.failure_threshold = 3 # Num failures before we slow down
        self.success_threshold = 10 # Num successes before we speed up

    def record_success(self):
        self.success_count += 1
        if self.success_count >= self.success_threshold:
            self.adjust_delay(speed_up=True)
            self.success_count = 0 # Reset counter

    def record_failure(self):
        self.failure_count += 1
        if self.failure_count >= self.failure_threshold:
            self.adjust_delay(speed_up=False)
            self.failure_count = 0 # Reset counter

    def adjust_delay(self, speed_up):
        if speed_up:
            self.current_delay = max(5, self.current_delay * 0.8)
            print(f"[GOVERNOR] Performance high. Reducing send delay to {self.current_delay:.2f}s")
        else:
            self.current_delay = min(60, self.current_delay * 1.5)
            print(f"[GOVERNOR] Failures detected. Increasing send delay to {self.current_delay:.2f}s")

    async def wait(self):
        await asyncio.sleep(self.current_delay)

governor = Governor()

# --- Email Sending Logic ---
async def send_email(recipient, subject, body):
    msg = MIMEMultipart()
    msg['From'] = f'"Your Name" <contact@{os.getenv("ROOT_DOMAIN")}>'
    msg['To'] = recipient
    msg['Subject'] = subject
    msg.attach(MIMEText(body, 'html'))

    try:
        server = smtplib.SMTP('localhost', 25) # Connect to local Postfix
        server.send_message(msg)
        server.quit()
        print(f"[SUCCESS] Email sent to {recipient}")
        governor.record_success()
        return True
    except Exception as e:
        print(f"[ERROR] Failed to send email to {recipient}: {e}")
        governor.record_failure()
        return False

async def main():
    # The recipient list is now passed via stdin from the run.sh script
    recipients = [line.strip() for line in sys.stdin if line.strip()]
    
    if not recipients:
        print("[WARN] Recipient list is empty. No emails to send.")
        return

    print(f"[INFO] Sender worker initiated. Processing {len(recipients)} recipients.")

    # --- Read Email Content ---
    try:
        with open('good_email.html', 'r') as f:
            email_body = f.read()
    except FileNotFoundError:
        print("[FATAL] 'good_email.html' not found. Cannot proceed.")
        return

    subject = "A Special Invitation Just For You"

    for recipient in recipients:
        await send_email(recipient, subject, email_body)
        await governor.wait() # The governor controls the pace

if __name__ == "__main__":
    asyncio.run(main())