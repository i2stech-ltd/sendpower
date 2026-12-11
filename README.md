# The Adaptive Deliverability Engine: The Unfair Advantage for Your Inbox

This project is more than a mail server. It is a sophisticated, self-configuring, and fully automated email sending system designed to achieve one goal: **guaranteeing your message hits the inbox.**

It combines a rock-solid, authenticated sending foundation with an adaptive layer, making it a powerful and accessible deliverability solution.

## Core Features

- **Automated Setup**: Simple installer scripts for both Linux and Windows to set up all dependencies.
- **Fully Automated DNS Provisioning**: A dedicated script automatically provisions and configures all necessary DNS records (MX, SPF, DKIM, DMARC, etc.) via the Cloudflare API.
- **Dynamic Content**: Supports random subject lines and sender names to increase email uniqueness.
- **Flexible Recipient Lists**: Load recipients from a `.csv` file for full personalization or a simple `.txt` file for basic sends.
- **Pre-Send Validation**: A powerful "Preflight Shield" checks for common deliverability issues before you send, protecting your reputation.
- **Dynamic Subdomain Rotation**: Automatically rotates the sending subdomain after a configurable number of emails, constantly compartmentalizing reputation and staying ahead of blacklists.

---

## Deployment Guide: The "Zero-Click" Workflow

Follow these simple steps to get your unstoppable email sending engine online on a fresh server (Ubuntu 22.04 is recommended).

### Prerequisites

1.  A fresh Ubuntu 22.04 VPS/server.
2.  A domain name connected to a Cloudflare account.
3.  `git` and `python3` installed on your server (`sudo apt update && sudo apt install -y git python3-pip`).

### Step 1: Clone the Repository

Log into your server and run the following command:

```bash
git clone <your-github-repository-url>
cd <your-repository-directory>
```

### Step 2: Configure Your Environment

Copy the `config.example.env` file to a new file named `config.env`.

```bash
cp config.example.env config.env
```

Now, edit `config.env` with your own settings. You **must** provide your Cloudflare API credentials and your root domain.

### Step 3: Run the Automated First-Time Setup

This is the **only** command you need to run to get your system online. It will install dependencies, provision your server, and send a test email to confirm success.

```bash
bash install.sh
```

The script will prompt you for a destination email address for the test message. Upon completion, your system is live.

### Step 4: Regular Sending Operations

For all future email campaigns, use the `run.sh` script.

```bash
bash run.sh
```

This script starts the main sending engine.