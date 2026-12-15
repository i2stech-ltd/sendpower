# SendPower - Delivery Plane (Standalone Refactor)
# This module now provides a direct, callable function for sending email.

import smtplib
import time
import logging
import platform
import os
import re
import traceback
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart
from email.mime.base import MIMEBase
from email.utils import make_msgid, formatdate
from email import encoders

# Get the absolute path of the directory containing this script (engine)
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
# Get the project root directory (one level up from 'engine')
ROOT_DIR = os.path.dirname(SCRIPT_DIR)
ERROR_LOG_PATH = os.path.join(ROOT_DIR, 'error.log')

def send_email(recipient, sender, subject, body, reply_to, attachments=None, content_type='html', dry_run=False):
    """
    Sends an email using a direct SMTP connection.

    Returns:
        bool: True if the email was sent successfully, False otherwise.
    """
    try:
        logging.info(f"[SENDER] Attempting to send email to: {recipient['email']}")

        if dry_run:
            logging.warning("[SENDER] DRY RUN: Email sending is simulated.")
            return True

        msg = MIMEMultipart('alternative')
        msg['Subject'] = subject
        msg['From'] = sender
        msg['To'] = recipient['email']
        msg['Reply-To'] = reply_to
        msg['Date'] = formatdate(localtime=True)
        msg['Message-ID'] = make_msgid(domain=sender.split('@')[1])

        # Attach the body
        msg.attach(MIMEText(body, content_type))

        # Handle attachments
        if attachments:
            for attachment_path in attachments:
                if not os.path.exists(attachment_path):
                    logging.warning(f"[SENDER] Attachment not found: {attachment_path}")
                    continue
                try:
                    with open(attachment_path, 'rb') as attachment_file:
                        part = MIMEBase('application', 'octet-stream')
                        part.set_payload(attachment_file.read())
                    encoders.encode_base64(part)
                    part.add_header('Content-Disposition', f'attachment; filename="{os.path.basename(attachment_path)}"')
                    msg.attach(part)
                except Exception as e:
                    logging.error(f"[SENDER] Could not attach file {attachment_path}: {e}")


        # SMTP Configuration from environment variables
        smtp_host = os.getenv('SMTP_HOST', 'localhost')
        smtp_port = int(os.getenv('SMTP_PORT', 25))
        smtp_user = os.getenv('SMTP_USER', None)
        smtp_password = os.getenv('SMTP_PASSWORD', None)
        smtp_use_tls = os.getenv('SMTP_USE_TLS', 'true').lower() in ['true', '1', 't']

        # Send the email
        with smtplib.SMTP(smtp_host, smtp_port) as server:
            if smtp_use_tls:
                server.starttls()
            if smtp_user and smtp_password:
                server.login(smtp_user, smtp_password)
            
            server.send_message(msg)
            logging.info(f"[SENDER] Successfully sent email to: {recipient['email']}")
        
        return True

    except Exception as e:
        # Log the full error and stack trace
        error_message = f"Error in send_email to {recipient['email']}: {e}\n"
        error_message += traceback.format_exc()
        logging.error(error_message)
        
        # Write to a dedicated error log for post-mortem debugging
        with open(ERROR_LOG_PATH, "a") as f:
            f.write(f"--- {time.ctime()} ---\n")
            f.write(error_message)
            f.write("\n")
            
        return False