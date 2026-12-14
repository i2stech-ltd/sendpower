# SendPower - Delivery Plane (Standalone Refactor)
# This module now provides a direct, callable function for sending email.

import smtplib
import time
import logging
import platform
import time
import os
import re
import traceback
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart
from email.mime.base import MIMEBase
from email.utils import make_msgid
from email import encoders

# Get the absolute path of the directory containing this script (engine)
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
# Get the project root directory (one level up from 'engine')
ROOT_DIR = os.path.dirname(SCRIPT_DIR)
ERROR_LOG_PATH = os.path.join(ROOT_DIR, 'error.log')
CANARY_LOG_PATH = os.path.join(ROOT_DIR, 'canary.log')

def send_email(recipient, sender, subject, body, reply_to, attachments=None, content_type='html', dry_run=False):
    try:
        # --- CANARY --- 
        with open(CANARY_LOG_PATH, "w") as f:
            f.write("Canary file created.")

        logging.info(f"[SENDER] Attempting to send email to: {recipient['email']}")
        # ... (rest of the function is the same)
    except Exception as e:
        # --- BRUTE FORCE ERROR LOGGING (Absolute Path) ---
        with open(ERROR_LOG_PATH, "w") as f:
            f.write(f"Error in send_email: {e}\n")
            f.write(traceback.format_exc())
        return False