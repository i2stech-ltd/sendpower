import os
import sys
from sender_worker import send_email

import argparse

def get_env(config_path, name, default=None):
    with open(config_path) as f:
        for line in f:
            if line.startswith(f"{name}="):
                return line.strip().split('=', 1)[1].strip('"\'')
    return os.getenv(name, default)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--dry-run", action="store_true", help="Simulate sending emails without actually sending them.")
    args = parser.parse_args()

    print("--- Running Test Email Sender ---")
    if args.dry_run:
        print("*** DRY RUN MODE ***")

    # Construct the path to the config.env file
    script_dir = os.path.dirname(os.path.abspath(__file__))
    root_dir = os.path.dirname(script_dir)
    config_path = os.path.join(root_dir, "config.env")

    if not os.path.exists(config_path):
        print(f"[ERROR] config.env not found at: {config_path}")
        sys.exit(1)

    # Read configuration
    print("[1/3] Reading configuration...")
    test_recipients_str = get_env(config_path, "TEST_EMAIL_RECIPIENTS")
    sender = get_env(config_path, "SENDER_EMAIL", "sender@example.com")
    subject = "This is a test email from SendPower"
    email_body_path = os.path.join(root_dir, get_env(config_path, "EMAIL_BODY_FILE", "good_email.html"))

    if not test_recipients_str:
        print("[ERROR] TEST_EMAIL_RECIPIENTS not found in config.env")
        sys.exit(1)

    test_recipients = [r.strip() for r in test_recipients_str.split(',')]

    try:
        with open(email_body_path, 'r') as f:
            email_body = f.read()
    except FileNotFoundError:
        print(f"[ERROR] Email body file not found at: {email_body_path}")
        sys.exit(1)

    print(f"[2/3] Found {len(test_recipients)} test recipients.")

    # Send test emails
    print("[3/3] Sending test emails...")
    success_count = 0
    failure_count = 0
    for recipient in test_recipients:
        print(f"  - Sending to: {recipient}")
        if send_email(recipient, sender, subject, email_body, dry_run=args.dry_run):
            success_count += 1
        else:
            failure_count += 1

    print("--- Test Complete ---")
    print(f"Successfully sent: {success_count}")
    print(f"Failed to send: {failure_count}")

if __name__ == "__main__":
    main()