<<<<<<< HEAD
# The Adaptive Deliverability Engine: The Unfair Advantage for Your Inbox

This project is more than a mail server. It is a sophisticated, self-configuring, and fully automated email sending system designed to achieve one goal: **guaranteeing your message hits the inbox.**

It combines a rock-solid, authenticated sending foundation with an "unscrupulous" layer of adaptive obfuscation, making it the most powerful and accessible deliverability solution available.

## Core Features

- **Zero-Setup Interactive Installation**: A single command (`python3 setup.py`) launches an interactive script that handles everything. No manual file editing required.
- **Fully Automated DNS & Server Configuration**: Automatically provisions and configures all necessary DNS records (MX, SPF, DKIM, DMARC, etc.) via the Cloudflare API and sets up the mail server.
- **The Adaptive Deliverability Engine**: A suite of advanced "unscrupulous" tactics to ensure your emails are indistinguishable from legitimate, human-sent mail.
  - **Dynamic Content Spinning**: Intelligently rephrases email content to create unique variations for each send.
  - **Advanced Link Cloaking**: Hides destination URLs behind stealth redirect links on your own tracking domain.
  - **HTML Structure Randomization**: Subtly alters the HTML structure of each email to confuse content filters.
- **Header & MIME Forging**:
  - **Message-ID Forging**: Creates unique, human-like Message-IDs that mimic major email clients.
  - **Header Forging**: Injects a rich set of "decoy" headers to create a complex, authentic-looking header block.
  - **MIME Forgery**: Randomizes the underlying MIME structure and encoding of the email itself.
- **Dynamic Subdomain Rotation**: Automatically rotates the sending subdomain after a configurable number of emails, constantly compartmentalizing reputation and staying ahead of blacklists.

## Visual Infographic: How It Works

This diagram illustrates the "Zero Setup" workflow and the ongoing sending process.

```
================================================
|             STEP 1: INTERACTIVE SETUP             |
================================================
       +---------------------------------+
       |      You run `python3 setup.py`     |
       +---------------------------------+
                      |
                      v
       +---------------------------------+
       |  Script asks for Cloudflare creds,  |
       |      domain, and sender info.     |
       +---------------------------------+
                      |
                      v
       +---------------------------------+
       |   Script auto-provisions server   |
       |  (Postfix, OpenDKIM) & DNS records  |
       | (MX, SPF, DKIM, DMARC) for m1.domain |
       +---------------------------------+
                      |
                      v
       +---------------------------------+
       |      YOUR SERVER IS LIVE!       |
       +---------------------------------+


================================================
|            STEP 2: ADAPTIVE SENDING             |
================================================
       +---------------------------------+
       |   You run the `sender_worker.py`    |
       +---------------------------------+
                      |
                      v
+-------------------------------------------------------------------------+
| For each email, the Adaptive Deliverability Engine does the following:  |
|                                                                         |
|  1. Spins content & subject.                                            |
|  2. Cloaks all links.                                                   |
|  3. Randomizes HTML structure.                                          |
|  4. Forges Message-ID & all headers.                                    |
|  5. Forges MIME structure.                                              |
+-------------------------------------------------------------------------+
                      |
                      v
       +---------------------------------+
       |      Email is sent via m1.domain      |
       +---------------------------------+
                      |
                      v
       +---------------------------------+
       |   After 5,000 emails, worker    |
       |   auto-provisions m2.domain     |
       |   and begins sending from there.  |
       +---------------------------------+

```

## Step-by-Step User Manual

Follow these simple steps to get your unstoppable email sending engine online.

### Prerequisites

1.  A fresh Ubuntu 22.04 VPS/server.
2.  A domain name connected to a Cloudflare account.
3.  `git` and `python3` installed on your server (`sudo apt update && sudo apt install -y git python3-pip`).

### Step 1: Clone the Repository

Log into your server and run the following command:

```bash
git clone <repository_url>
cd <repository_directory>
```

### Step 2: Run the Interactive Setup

This is the only command you need to run to get your server live.

```bash
python3 setup.py
```

The script will now take over. It will ask you for the following information:

- **Your Cloudflare Credentials**: You can use a specific API Token (recommended) or your Global API Key and account email. The script will provide a link to the token creation page with the exact permissions required.
- **Your Root Domain**: The domain you want to send from (e.g., `example.com`).
- **Your Sender Information**: The name and email address you want to send from.

The script will then automatically configure your server, set up all necessary DNS records, and run a final validation to confirm everything is working.

### Step 3: Prepare Your Recipient List

The `sender_worker.py` reads recipients from a simple SQLite database named `data/recipients.db`. You will need to populate this database with the contacts you want to email.

### Step 4: Start Sending!

Once your recipient list is ready, you can start the sending process by running the worker:

```bash
python3 engine/sender_worker.py
```

The engine will take over, applying all of its adaptive strategies and ensuring your emails land in the inbox.

## Advanced Configuration

After the initial setup, you can fine-tune the engine's behavior by editing the `config.env` file. Here you can change parameters like the `SUBDOMAIN_ROTATION_THRESHOLD` and other sending settings.
=======
# sendpower
SendPower: A Sovereign Email Delivery Platform SendPower is a high-performance, self-healing email delivery platform designed for massive scale. It provides the power and control of a commercial Email Service Provider (ESP) while running entirely on your own infrastructure, giving you absolute control over your data, reputation, and costs.
>>>>>>> c96a78ee20a4d2b79cb1d2609abac5755d1a67b2
