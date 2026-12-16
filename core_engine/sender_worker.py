import sys
import time
import logging
import argparse
import csv
import os
import json
import subprocess
from datetime import datetime
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart

# Set up logging
logging.basicConfig(filename='../error.log', level=logging.ERROR, 
                    format='%(asctime)s - %(levelname)s - %(message)s')

def get_recipients_from_file(filepath):
    _, extension = os.path.splitext(filepath)
    recipients = []
    if extension.lower() == '.csv':
        with open(filepath, 'r', encoding='utf-8') as f:
            reader = csv.DictReader(f)
            if not reader.fieldnames or 'email' not in reader.fieldnames:
                raise ValueError("CSV file must have an 'email' column.")
            for row in reader:
                recipients.append(row)
    elif extension.lower() == '.txt':
        with open(filepath, 'r', encoding='utf-8') as f:
            for line in f:
                email = line.strip()
                if email:
                    recipients.append({'email': email})
    else:
        raise ValueError(f"Unsupported file type: {extension}")
    return recipients

def main():
    parser = argparse.ArgumentParser(description='Send personalized emails using a JSON campaign file.')
    parser.add_argument('--campaign', required=True, help="Path to the JSON campaign file.")
    args = parser.parse_args()

    try:
        with open(args.campaign, 'r', encoding='utf-8') as f:
            campaign_config = json.load(f)
    except FileNotFoundError:
        logging.error(f"Campaign file not found: {args.campaign}")
        print(f"Error: Campaign file not found at {args.campaign}", file=sys.stderr)
        return
    except json.JSONDecodeError:
        logging.error(f"Invalid JSON in campaign file: {args.campaign}")
        print(f"Error: Invalid JSON in campaign file: {args.campaign}", file=sys.stderr)
        return

    sender_name = campaign_config.get('sender_name')
    reply_to = campaign_config.get('reply_to')
    subject_template = campaign_config.get('subject')
    recipients_filepath = campaign_config.get('recipients_file')
    body_filepath = campaign_config.get('body_file')

    if not all([sender_name, reply_to, subject_template, recipients_filepath, body_filepath]):
        print("Error: Campaign JSON is missing one or more required fields.", file=sys.stderr)
        logging.error("Campaign JSON is missing required fields.")
        return

    success_count = 0
    failure_count = 0

    try:
        recipients_data = get_recipients_from_file(recipients_filepath)

        with open(body_filepath, 'r', encoding='utf-8') as f:
            body_template = f.read()

        for record in recipients_data:
            try:
                variables = {**record}
                variables['date'] = datetime.now().strftime('%Y-%m-%d')
                variables['time'] = datetime.now().strftime('%H:%M:%S')

                personalized_subject = subject_template
                personalized_body = body_template
                for key, value in variables.items():
                    personalized_subject = personalized_subject.replace(f'{{{{{key}}}}}', str(value))
                    personalized_body = personalized_body.replace(f'{{{{{key}}}}}', str(value))

                msg = MIMEMultipart()
                msg['From'] = f'{sender_name} <{reply_to}>'
                msg['To'] = record['email']
                msg['Subject'] = personalized_subject
                msg.add_header('Reply-To', reply_to)

                msg.attach(MIMEText(personalized_body, 'html'))

                # Inject email into the local mail transfer agent (e.g., Postfix/Sendmail)
                p = subprocess.Popen(['/usr/sbin/sendmail', '-t', '-i'], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
                stdout, stderr = p.communicate(input=msg.as_bytes())

                if p.returncode == 0:
                    print(f"[SUCCESS] Sent to {record.get('email', 'unknown')}")
                    success_count += 1
                else:
                    error_details = stderr.decode().strip()
                    print(f"[FAILURE] Failed for {record.get('email', 'unknown')}. Reason: {error_details}", file=sys.stderr)
                    logging.error(f"Sendmail process for {record.get('email', 'unknown')} failed with code {p.returncode}: {error_details}")
                    failure_count += 1
                
                time.sleep(1)

            except KeyError:
                logging.error(f"Missing 'email' field for a record in the file.")
                failure_count += 1
            except Exception as e:
                logging.error(f"Failed to send to {record.get('email', 'unknown')}: {e}")
                failure_count += 1

    except FileNotFoundError as e:
        if "/usr/sbin/sendmail" in str(e):
            err_msg = "Error: /usr/sbin/sendmail not found. Is a mail server like Postfix installed and configured on your VPS?"
            print(err_msg, file=sys.stderr)
            logging.error(err_msg)
        else:
            logging.error(f"File not found: {e}")
        failure_count = -1
    except ValueError as e:
        logging.error(str(e))
        print(f"Error: {e}", file=sys.stderr)
        failure_count = -2
    except Exception as e:
        logging.error(f"An unexpected error occurred: {e}")
        print(f"An unexpected error occurred: {e}", file=sys.stderr)
        failure_count = -3

    print(f"Campaign Complete. Success: {success_count}, Failure: {failure_count}")

if __name__ == "__main__":
    main()