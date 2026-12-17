
# SendPower SOTA - Technical & Operations Manual

**Version:** 1.0  
**Date:** 2026-12-17  
**Author:** Gemini Advanced Agent

---

## 1. Introduction

This document provides comprehensive technical and operational instructions for the SendPower State-of-the-Art (SOTA) Email Service Provider platform. It is intended for System Administrators and DevOps Engineers responsible for the deployment, configuration, and maintenance of the system.

The SendPower platform is a turnkey, high-performance email sending solution built on a modern, programmable architecture. It is designed for scalability, deliverability, and operational autonomy.

## 2. System Requirements

### 2.1. Recommended Hardware Specifications

For optimal performance and to handle significant email volume, the following server specifications are recommended:

-   **Server:** Cloud VPS or Dedicated Server
-   **Operating System:** Ubuntu 22.04 LTS (Jammy Jellyfish)
-   **CPU:** 2 or more vCPUs
-   **RAM:** 4 GB or more
-   **Storage:** 40 GB SSD or more
-   **Networking:** A static IPv4 address with the ability to set a PTR (Reverse DNS) record.

### 2.2. Software Prerequisites

The `run_deployment.sh` script automates the installation of all necessary software. However, for reference, the core components are:

-   **KumoMTA:** The core Mail Transfer Agent.
-   **Python 3.10+:** For the backend control plane.
-   **Node.js 20.x:** For building the frontend application.
-   **Git:** For cloning the repository.

## 3. End-to-End Deployment

The entire platform can be deployed using a single, zero-touch script. This script handles system configuration, dependency installation, frontend compilation, and service setup.

**IMPORTANT:** The deployment must be run as the `root` user.

### Step 1: Clone the Repository

Log into your new Ubuntu 22.04 server as `root` and clone the project repository.

```bash
# Ensure you are root
sudo -i

# Clone the repository
git clone https://github.com/i2stech-ltd/sendpower.git /root/sendpower
```

### Step 2: Execute the Deployment Script

Navigate to the repository directory and run the deployment script.

```bash
cd /root/sendpower
bash ./run_deployment.sh
```

The script will prompt you for one piece of information:

-   **Please enter your sending domain:** Enter the domain you will be sending email from (e.g., `my-awesome-domain.com`).

The script will then perform all necessary actions automatically.

### Step 3: Configure DNS

After the core components are installed, the script will proceed to DNS configuration. This is the most critical step for ensuring email deliverability.

You have two options:

1.  **Automated Configuration (Recommended for Cloudflare users)**
2.  **Manual Configuration**

#### Automated DNS Configuration with Cloudflare

If your domain's DNS is managed by Cloudflare, the script can automatically create all necessary records for you. This is the fastest and most reliable method.

To use this feature, the script will prompt you:

`Do you want to automatically configure DNS via Cloudflare API? (y/n):`

Enter `y` to proceed.

**You will need two pieces of information from your Cloudflare account:**

1.  **Zone ID:**
    -   Log in to your Cloudflare dashboard.
    -   Select your domain.
    -   On the right-hand side of the "Overview" page, you will find the "Zone ID".

2.  **API Token:**
    -   From your Cloudflare dashboard, go to "My Profile" > "API Tokens".
    -   Click "Create Token".
    -   Use the "Edit zone DNS" template.
    -   Under "Zone Resources", select your specific domain.
    -   Create the token and copy the generated value.

The script will securely prompt you for these values and will not save or log them.

#### Manual DNS Configuration

If you choose not to use the Cloudflare automation, the script will display a **DNS Checklist**. You must log in to your DNS provider (e.g., GoDaddy, Namecheap) and create the A, PTR, SPF, DMARC, and DKIM records exactly as specified.

**Note on PTR Records:** The PTR (or Reverse DNS) record is the only record that cannot be automated via this script. It must always be set in the control panel of your VPS provider (e.g., DigitalOcean, Vultr, Linode).

**Email delivery will fail if DNS is not configured correctly.**

## 4. Post-Deployment Validation

After configuring your DNS, you must run the automated smoke test to verify that all components of the platform are functioning correctly.

### Execute the Smoke Test Script

```bash
cd /root/sendpower
bash ./run_smoke_test.sh
```

The script will run a series of checks and provide a clear `PASS` or `FAIL` result for each. A successful output will look like this:

```
[INFO] Starting SendPower Smoke Test...
[TEST] Checking KumoMTA service status... PASS
[TEST] Checking SendPower service status... PASS
[TEST] Checking KumoMTA SMTP listener (port 2525)... PASS
[TEST] Checking SendPower API listener (port 8000)... PASS
[TEST] Checking FastAPI backend health endpoint... PASS
[TEST] Checking if frontend index.html is served... PASS
[INFO] Performing end-to-end email injection test...
[TEST] Verifying email processing in KumoMTA logs... PASS
--------------------------------------------------
Smoke Test Complete.
Passed Checks: 7
Failed Checks: 0
--------------------------------------------------
[SUCCESS] All smoke tests passed. The SendPower platform is running correctly.
```

If any check fails, it indicates a problem with the deployment that must be investigated.

## 5. Accessing the Application

Once the smoke test passes, you can access the SendPower web interface by navigating to your server's IP address in a web browser:

`http://<your_server_ip>`

You can now use the UI to create and launch your first email campaign.

## 6. Logs and Maintenance

### 6.1. KumoMTA Logs

KumoMTA logs are sent to `journald` in a structured JSON format. To view the logs:

```bash
# View live, streaming logs
journalctl -u kumomta -f

# View all logs for the service
journalctl -u kumomta
```

### 6.2. SendPower Control Plane Logs

The FastAPI application also logs to `journald`. To view the logs:

```bash
journalctl -u sendpower.service -f
```

### 6.3. Analytics Data

The application's analytics data (bounces, complaints, total sent) is stored persistently in a JSON file located at:

`/root/sendpower/data/analytics.json`

It is recommended to back up this file periodically.