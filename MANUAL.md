# SendPower Deployment Manual

This manual provides the definitive step-by-step workflow for deploying the SendPower platform on a fresh server.

## The "Zero-Click" Workflow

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