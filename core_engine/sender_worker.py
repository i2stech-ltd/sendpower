import smtplib
import time
import logging
import argparse
import csv
from datetime import datetime
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart

# Set up logging
logging.basicConfig(filename='../error.log', level=logging.ERROR, 
                    format='%(asctime)s - %(levelname)s - %(message)s')

def main():
    parser = argparse.ArgumentParser(description='Send personalized emails using a CSV file.')
    parser.add_argument('--sender-name', required=True)
    parser.add_argument('--reply-to', required=True)
    parser.add_argument('--subject', required=True)
    parser.add_argument('--recipients', required=True, help="Path to the CSV file. Must contain an 'email' column.")
    parser.add_argument('--body', required=True)
    args = parser.parse_args()

    # SMTP Configuration (placeholders)
    SMTP_HOST = 'smtp.gmail.com'
    SMTP_PORT = 587
    SMTP_USERNAME = 'your_email@gmail.com'  # Replace with your email
    SMTP_PASSWORD = 'your_password'          # Replace with your password

    success_count = 0
    failure_count = 0

    try:
        with open(args.recipients, 'r', encoding='utf-8') as f:
            reader = csv.DictReader(f)
            recipients_data = list(reader)
            if not reader.fieldnames or 'email' not in reader.fieldnames:
                raise ValueError("CSV file must have an 'email' column.")

        with open(args.body, 'r', encoding='utf-8') as f:
            body_template = f.read()

        server = smtplib.SMTP(SMTP_HOST, SMTP_PORT)
        server.starttls()
        server.login(SMTP_USERNAME, SMTP_PASSWORD)

        for record in recipients_data:
            try:
                # Prepare variables
                variables = {**record} # Copy record to a mutable dict
                variables['date'] = datetime.now().strftime('%Y-%m-%d')
                variables['time'] = datetime.now().strftime('%H:%M:%S')

                # Personalize subject and body
                personalized_subject = args.subject
                personalized_body = body_template
                for key, value in variables.items():
                    personalized_subject = personalized_subject.replace(f'{{{{{key}}}}}', str(value))
                    personalized_body = personalized_body.replace(f'{{{{{key}}}}}', str(value))

                msg = MIMEMultipart()
                msg['From'] = f'{args.sender_name} <{SMTP_USERNAME}>'
                msg['To'] = record['email']
                msg['Subject'] = personalized_subject
                msg.add_header('Reply-To', args.reply_to)

                msg.attach(MIMEText(personalized_body, 'html'))

                server.send_message(msg)
                success_count += 1
                time.sleep(1)  # Respect rate limits
            except KeyError as e:
                logging.error(f"Missing 'email' field for a record in the CSV.")
                failure_count += 1
            except Exception as e:
                logging.error(f"Failed to send to {record.get('email', 'unknown')}: {e}")
                failure_count += 1

        server.quit()

    except FileNotFoundError as e:
        logging.error(f"File not found: {e}")
        failure_count = -1
    except Exception as e:
        logging.error(f"An unexpected error occurred: {e}")
        failure_count = -3

    print(f"Success: {success_count}, Failure: {failure_count}")

if __name__ == "__main__":
    main()