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

### Step 2: Install Dependencies

This is the **only** setup command you need to run. It will install all necessary Python libraries.

```bash
bash install.sh
```

### Step 3: Configure Your Environment

Copy the `config.example.env` file to a new file named `config.env`.

```bash
cp config.example.env config.env
```

Now, edit `config.env` with your own settings. You **must** provide your Cloudflare API credentials and your root domain.

### Step 4: Run the Automated Execution Sequence

This is the master script that you will run for all subsequent operations. It automatically handles key generation, DNS provisioning, and starts the sending engine in the correct order.

```bash
bash run.sh
```

The engine will now take over, applying all of its adaptive strategies and ensuring your emails land in the inbox.