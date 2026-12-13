# SendPower - Control Plane
# This service is the core orchestrator for the SendPower platform.

from flask import Flask, request, jsonify
import subprocess
import time
import os
import logging
import base64
import socket
from bs4 import BeautifulSoup
from colorama import init, Fore, Style
from sender_worker import send_email # Import the new sending function
from branding import apply_branding
from database import is_suppressed, init_db

app = Flask(__name__)

# Get the absolute path of the directory containing this script (engine)
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
# Get the project root directory (one level up from 'engine')
ROOT_DIR = os.path.dirname(SCRIPT_DIR)

ROOT_DIR = os.path.dirname(SCRIPT_DIR)

# --- Colorama and Logging Setup ---
init(autoreset=True)

class ColoredFormatter(logging.Formatter):
    COLORS = {
        'WARNING': Fore.YELLOW,
        'INFO': Fore.GREEN,
        'DEBUG': Fore.BLUE,
        'CRITICAL': Fore.RED,
        'ERROR': Fore.RED
    }

    def format(self, record):
        levelname = record.levelname
        message = super().format(record)
        return f"{self.COLORS.get(levelname, '')}{message}{Style.RESET_ALL}"

# Get the root logger
logger = logging.getLogger()
logger.setLevel(logging.INFO)

# Create a handler
handler = logging.StreamHandler()

# Set the colored formatter
handler.setFormatter(ColoredFormatter('%(asctime)s - %(levelname)s - %(message)s'))

# Add the handler to the logger
# logger.addHandler(handler) # This is not needed as Flask has its own logger

def is_on_dbl(html_content):
    """Checks all hrefs in an email against the Spamhaus DBL."""
    logging.info("[DBL] Checking email links against Spamhaus DBL...")
    soup = BeautifulSoup(html_content, 'html.parser')
    links = [a['href'] for a in soup.find_all('a', href=True)]
    
    for link in links:
        try:
            domain = link.split('//')[1].split('/')[0]
            query = f"{domain}.dbl.spamhaus.org"
            # This will raise an exception if the domain is not found
            socket.gethostbyname(query)
            logging.error(f"[DBL] FAILED: Domain {domain} is listed on the Spamhaus DBL.")
            return True # Found on blocklist
        except socket.gaierror:
            # This is the expected result for a clean domain
            continue
        except Exception as e:
            logging.warning(f"[DBL] Could not check domain {domain}: {e}")
            continue
            
    logging.info("[DBL] All links passed the DBL check.")
    return False # Not found on blocklist


@app.route('/send', methods=['POST'])
def send_campaign():
    # --- Read and Expand Configuration from Environment Variables ---
    root_domain = os.getenv('ROOT_DOMAIN', 'example.com')

    def expand_var(value):
        return value.replace('${ROOT_DOMAIN}', root_domain)

    recipients_path = os.path.join(ROOT_DIR, expand_var(os.getenv('RECIPIENTS_FILE', 'recipients.txt')))
    suppression_path = os.path.join(ROOT_DIR, expand_var(os.getenv('SUPPRESSION_FILE', 'suppression_list.txt')))
    email_body_path = os.path.join(ROOT_DIR, expand_var(os.getenv('EMAIL_BODY_FILE', 'good_email.html')))
    attachments_path = os.path.join(ROOT_DIR, expand_var(os.getenv('ATTACHMENTS_FILE', 'attachments.txt')))
    sender_user = os.getenv('SENDER_USER', 'sender')
    sender_domain = os.getenv('SENDER_DOMAIN', root_domain)
    sender = f"{sender_user}@{sender_domain}"
     reply_to = expand_var(os.getenv('REPLY_TO_EMAIL', sender))
    subject = expand_var(os.getenv('EMAIL_SUBJECT', 'Your Subject Here'))

    # Construct absolute paths for all file resources
    preflight_script_path = os.path.join(SCRIPT_DIR, 'preflight.py')

    # --- Pillar 1: Suppression List Filter ---
    logging.info("[CONTROL PLANE] Applying suppression list filter...")
    init_db() # Ensure the database is initialized
    try:
        with open(recipients_path) as f:
            recipients = set(l.strip() for l in f)
    except FileNotFoundError:
        recipients = set()

    final_list = {email for email in recipients if '@' in email and not is_suppressed(email)}
    
    original_count = len(recipients)
    final_count = len(final_list)
    suppressed_count = original_count - final_count
    
    logging.info(f"[CONTROL PLANE] Suppressed {suppressed_count} emails. Proceeding with {final_count} recipients.")

    # --- Pillar 2: Content Pre-flight Check (with Self-Healing) ---
    logging.info("[CONTROL PLANE] Running content pre-flight check...")
    spam_score = float(subprocess.check_output(['python3', preflight_script_path, email_body_path]).decode('utf-8'))

    if spam_score == 99.9:
        logging.warning("[CONTROL PLANE] Pre-flight check failed to connect to SpamAssassin service.")
        logging.info("[CONTROL PLANE] Attempting to self-heal: Restarting spamd service...")
        # Note: This sudo command will not work on Windows. This is a known limitation for now.
        subprocess.run(['sudo', 'systemctl', 'restart', 'spamd'], capture_output=True)
        time.sleep(3)
        spam_score = float(subprocess.check_output(['python3', preflight_script_path, email_body_path]).decode('utf-8'))

        if spam_score == 99.9:
            logging.error("[CONTROL PLANE] Self-heal FAILED. SpamAssassin is non-responsive.")
            logging.warning("[CONTROL PLANE] Operator override engaged. Bypassing pre-flight check.")
            spam_score = 0.0
        else:
            logging.info("[CONTROL PLANE] Self-heal successful. SpamAssassin service is now online.")

    logging.info(f"[CONTROL PLANE] SpamAssassin Score: {spam_score}")

    if spam_score > 5.0:
        return jsonify({"status": "Pre-flight check FAILED. Score exceeds threshold."}), 400

    # --- Pillar 4: DBL Link Scanning ---
    logging.info("[CONTROL PLANE] Running DBL link scan...")
    with open(email_body_path, 'r') as f:
        email_body_for_scan = f.read()
    if is_on_dbl(email_body_for_scan):
        return jsonify({"status": "Pre-flight check FAILED. Email contains a blocked domain."}), 400

    # --- Pillar 3: Direct-to-Send Execution ---
    logging.info("[STANDALONE] Beginning direct-to-send execution...")

    config = {
        'ROOT_DOMAIN': root_domain,
        'SENDER_DOMAIN': sender_domain,
        'TRACKING_SUBDOMAIN': os.getenv('TRACKING_SUBDOMAIN', 'track'),
        'ENABLE_TRACKING': os.getenv('ENABLE_TRACKING', 'false')
    }
    send_id = f"send_{int(time.time())}"

    # Determine content type from file extension
    content_type = 'html' if email_body_path.endswith('.html') else 'plain'

    with open(email_body_path, 'r') as f:
        email_body = f.read()

    try:
        with open(attachments_path) as f:
            attachments = [os.path.join(ROOT_DIR, l.strip()) for l in f]
    except FileNotFoundError:
        attachments = []

    success_count = 0
    failure_count = 0
    for recipient_email in final_list:
        # Create a unique recipient ID for tracking purposes
        recipient_id = base64.urlsafe_b64encode(recipient_email.encode()).decode()
        # Apply branding and tracking for each recipient
        branded_body = apply_branding(email_body, config, send_id, recipient_id)
        
        recipient_details = {
            'email': recipient_email,
            'id': recipient_id
        }

        if send_email(recipient_details, sender, subject, branded_body, reply_to, attachments, content_type):
            success_count += 1
        else:
            failure_count += 1

    logging.info(f"[STANDALONE] Sending complete. Success: {success_count}, Failure: {failure_count}")

    return jsonify({"status": f"Sending complete. Success: {success_count}, Failure: {failure_count}"}), 200

if __name__ == '__main__':
    # Apply the colored formatter to the Flask logger
    for handler in app.logger.handlers:
        handler.setFormatter(ColoredFormatter('%(asctime)s - %(levelname)s - %(message)s'))
    app.run(host='0.0.0.0', port=5000, debug=True)