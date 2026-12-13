# SendPower - Delivery Plane (Standalone Refactor)
# This module now provides a direct, callable function for sending email.

import smtplib
import logging
import platform
import time
import os
import re
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart
from email.mime.base import MIMEBase
from email.utils import make_msgid
from email import encoders

def send_email(recipient, sender, subject, body, reply_to, attachments=None, content_type='html', dry_run=False):
    """
    Sends a single email using the local Postfix server on Linux.
    Constructs a multipart email with both HTML and plain-text parts,
    and optionally attaches files with Exchange-compliant headers.
    """
    logging.info(f"[SENDER] Attempting to send email to: {recipient['email']}")
    try:
        # Create the root message
        if attachments:
            msg = MIMEMultipart('mixed')
        else:
            msg = MIMEMultipart('alternative')

        msg['Subject'] = subject
        msg['From'] = sender
        msg['To'] = recipient['email']
        msg['Reply-To'] = reply_to
        msg['Message-ID'] = make_msgid(domain=os.getenv('SENDER_DOMAIN', ''))
        msg['Date'] = time.strftime('%a, %d %b %Y %H:%M:%S %z')

        # RFC 8058 One-Click Unsubscribe Headers
        unsubscribe_url = f"http://{os.getenv('SENDER_DOMAIN', '')}/unsubscribe?id={recipient.get('id', '')}"
        msg['List-Unsubscribe'] = f'<{unsubscribe_url}>'
        msg['List-Unsubscribe-Post'] = 'List-Unsubscribe=One-Click'

        # Create the body part
        body_part = MIMEMultipart('alternative')
        
        # Convert HTML to plain text for the alternative part
        # This is a simple conversion, a more robust solution would use a library like html2text
        plain_body = re.sub('<[^<]+?>', '', body)
        
        body_part.attach(MIMEText(plain_body, 'plain'))
        body_part.attach(MIMEText(body, 'html'))
        
        # Attach the body part to the root message
        msg.attach(body_part)

        # Handle attachments
        if attachments:
            for path in attachments:
                try:
                    with open(path, 'rb') as attachment:
                        part = MIMEBase('application', 'octet-stream')
                        part.set_payload(attachment.read())
                        encoders.encode_base64(part)
                        
                        # Microsoft Exchange-compliant headers
                        filename = os.path.basename(path)
                        part.add_header('Content-Type', f'application/octet-stream; name="{filename}"')
                        part.add_header('Content-Disposition', f'attachment; filename="{filename}"')
                        
                        msg.attach(part)
                        logging.info(f"[SENDER] Attached file: {filename}")
                except FileNotFoundError:
                    logging.error(f"[SENDER] Attachment not found: {path}")
                except Exception as e:
                    logging.error(f"[SENDER] Could not attach file {path}: {e}")

        # Platform-specific sending logic
        if dry_run or platform.system() != "Linux":
            # On non-Linux systems (like Windows), or if dry_run is True, simulate the send for testing
            logging.info(f"[SENDER] DRY RUN: Would send email to {recipient['email']}.")
            # To simulate a real-world delay
            import time
            time.sleep(0.1)
        else:
            # On Linux, send the email using smtplib to Postfix
            with smtplib.SMTP('localhost', 25) as server:
                server.send_message(msg)
            logging.info(f"[SENDER] Successfully sent email to: {recipient['email']} (via Postfix)")
        return True

    except Exception as e:
        logging.error(f"[SENDER] FAILED to send email to: {recipient['email']}")
        logging.error(f"[SENDER] Error: {e}")
        return False