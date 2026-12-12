# SendPower - Delivery Plane (Standalone Refactor)
# This module now provides a direct, callable function for sending email.

import smtplib
import logging
import platform
from email.mime.text import MIMEText

def send_email(recipient, sender, subject, body, reply_to, content_type='plain', dry_run=False):
    """
    Sends a single email using the local Postfix server on Linux.
    On other OSes, it performs a dry run for testing purposes.
    """
    logging.info(f"[SENDER] Attempting to send email to: {recipient}")
    try:
        # Create the email message
        msg = MIMEText(body, content_type)
        msg['Subject'] = subject
        msg['From'] = sender
        msg['To'] = recipient
        msg['Reply-To'] = reply_to

        # Platform-specific sending logic
        if dry_run or platform.system() != "Linux":
            # On non-Linux systems (like Windows), or if dry_run is True, simulate the send for testing
            logging.info(f"[SENDER] DRY RUN: Would send email to {recipient}.")
            # To simulate a real-world delay
            import time
            time.sleep(0.1)
        else:
            # On Linux, send the email using smtplib to Postfix
            with smtplib.SMTP('localhost', 25) as server:
                server.send_message(msg)
            logging.info(f"[SENDER] Successfully sent email to: {recipient} (via Postfix)")
        return True

    except Exception as e:
        logging.error(f"[SENDER] FAILED to send email to: {recipient}")
        logging.error(f"[SENDER] Error: {e}")
        return False