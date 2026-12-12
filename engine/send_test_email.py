#!/usr/bin/env python3
"""Sends a single test email to confirm the system is working."""

import argparse
from pathlib import Path
import sys

# Add the engine directory to the Python path to allow imports
engine_dir = Path(__file__).resolve().parent
if str(engine_dir) not in sys.path:
    sys.path.insert(0, str(engine_dir))

# Now we can import from sender_worker
from sender_worker import EmailSender, load_env, ROOT
from branding import display_brand


def send_test_email(recipient_email: str):
    """Constructs and sends a single test email."""
    print(f"\n[TEST] Attempting to send a test email to {recipient_email}...")

    try:
        env = load_env(ROOT / "config.env")
        sender = EmailSender(env)

        # Create a simple email message
        subject = "SendPower Test: Your System is Live!"
        body_text = (
            "Congratulations!\n\n"
            "This email was sent by your newly configured SendPower instance. "
            "The entire stack, from DKIM key generation to DNS provisioning and sending, has been successfully automated.\n\n"
            "You can now start your campaigns by running: bash run.sh"
        )
        
        # The sender expects a dictionary, similar to a CSV row
        recipient_data = {
            "email": recipient_email,
            "first_name": "Valued User", # Generic fallback
        }

        # The sender's main method returns True on success, False on failure
        success = sender.send_one_email(recipient_data, subject, body_text, attachments=None)

        if success:
            print(f"[SUCCESS] Test email successfully sent to {recipient_email}.")
            print("          Please check your inbox (and spam folder, just in case). GMail may take a few minutes to deliver.")
        else:
            print("[FAILURE] The test email could not be sent. Please check the logs above for errors.", file=sys.stderr)
            # The sender logs the specific error, so we just need to indicate failure here.

    except FileNotFoundError:
        print("[ERROR] config.env not found. Please copy config.example.env to config.env and fill it out.", file=sys.stderr)
        sys.exit(1)
    except Exception as e:
        print(f"[ERROR] An unexpected error occurred during the test send: {e}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Send a test email.")
    parser.add_argument("-r", "--recipient", required=True, help="The email address to send the test message to.")
    args = parser.parse_args()
    send_test_email(args.recipient)