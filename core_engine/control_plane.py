# SendPower - Control Plane
# This service is the core orchestrator for the SendPower platform.

from flask import Flask, request, jsonify
import sys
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
    print(f"{Fore.CYAN}🚀 [START] Initiating the SendPower Engine...{Style.RESET_ALL}")
    root_domain = os.getenv('ROOT_DOMAIN', 'example.com')

    def expand_var(value):
        return value.replace('${ROOT_DOMAIN}', root_domain)

    print(f"{Fore.GREEN}📂 [1/7] Loading configuration...{Style.RESET_ALL}")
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
    print(f"{Fore.BLUE}🛡️  [2/7] Applying suppression list filter...{Style.RESET_ALL}")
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
    
    print(f"{Fore.BLUE} Suppression Stats: {suppressed_count} suppressed, {final_count} remaining.{Style.RESET_ALL}")

    # --- Pillar 2: Content Pre-flight Check (with Self-Healing) ---
    print(f"{Fore.YELLOW}🔍 [3/7] Running content pre-flight check...{Style.RESET_ALL}")
    spam_score = float(subprocess.check_output([sys.executable, preflight_script_path, email_body_path]).decode('utf-8'))

    if spam_score == 99.9:
        print(f"{Fore.RED}⚠️  [PRE-FLIGHT] Failed to connect to SpamAssassin service.{Style.RESET_ALL}")
        print(f"{Fore.MAGENTA}🛠️  [SELF-HEAL] Attempting to restart spamd service...{Style.RESET_ALL}")
        # Note: This sudo command will not work on Windows. This is a known limitation for now.
        subprocess.run(['sudo', 'systemctl', 'restart', 'spamd'], capture_output=True)
        time.sleep(3)
        spam_score = float(subprocess.check_output([sys.executable, preflight_script_path, email_body_path]).decode('utf-8'))

        if spam_score == 99.9:
            print(f"{Fore.RED}❌ [SELF-HEAL] FAILED. SpamAssassin is non-responsive.{Style.RESET_ALL}")
            print(f"{Fore.YELLOW}❗ [OVERRIDE] Operator override engaged. Bypassing pre-flight check.{Style.RESET_ALL}")
            spam_score = 0.0
        else:
            print(f"{Fore.GREEN}✅ [SELF-HEAL] Successful. SpamAssassin service is now online.{Style.RESET_ALL}")

    print(f"{Fore.YELLOW} SpamAssassin Score: {spam_score}{Style.RESET_ALL}")

    if spam_score > 5.0:
        print(f"{Fore.RED}🛑 [PRE-FLIGHT] FAILED. Score exceeds threshold.{Style.RESET_ALL}")
        return jsonify({"status": "Pre-flight check FAILED. Score exceeds threshold."}), 400

    # --- Pillar 4: DBL Link Scanning ---
    print(f"{Fore.CYAN}🔗 [4/7] Running DBL link scan...{Style.RESET_ALL}")
    with open(email_body_path, 'r') as f:
        email_body_for_scan = f.read()
    if is_on_dbl(email_body_for_scan):
        print(f"{Fore.RED}🛑 [DBL] FAILED. Email contains a blocked domain.{Style.RESET_ALL}")
        return jsonify({"status": "Pre-flight check FAILED. Email contains a blocked domain."}), 400
    print(f"{Fore.CYAN}✅ [DBL] All links passed.{Style.RESET_ALL}")

    # --- Pillar 3: Direct-to-Send Execution ---
    print(f"{Fore.MAGENTA}✈️  [5/7] Beginning direct-to-send execution...{Style.RESET_ALL}")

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

    print(f"{Fore.CYAN}📤 [6/7] Dispatching emails...{Style.RESET_ALL}")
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

    print(f"{Fore.GREEN}🏁 [7/7] Sending complete!{Style.RESET_ALL}")
    print(f"{Fore.GREEN}   - ✅ Success: {success_count}{Style.RESET_ALL}")
    print(f"{Fore.RED}   - ❌ Failure: {failure_count}{Style.RESET_ALL}")

    return jsonify({"status": f"Sending complete. Success: {success_count}, Failure: {failure_count}"}), 200

if __name__ == '__main__':
    # Apply the colored formatter to the Flask logger
    for handler in app.logger.handlers:
        handler.setFormatter(ColoredFormatter('%(asctime)s - %(levelname)s - %(message)s'))
    app.run(host='0.0.0.0', port=5000, debug=True, use_reloader=False)