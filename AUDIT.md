# SendPower Project Audit

This document provides a comprehensive audit of the SendPower project, detailing its architecture, end-to-end logic, and key components.

## 1. Project Overview

SendPower is a self-hosted email sending platform designed for bulk email campaigns. It provides a complete solution for deploying and managing a mail server, including DNS provisioning, bounce handling, and unsubscribe management. The project is designed to be deployed on a Linux VPS and leverages Postfix as its core Mail Transfer Agent (MTA).

## 2. Architecture

The SendPower architecture is composed of several key components that work together to provide a complete email sending solution.

### 2.1. Core Components

*   **Deployment Script (`deploy.sh`):** This is the main entry point for deploying the SendPower platform. It automates the entire setup process, including installing dependencies, configuring Postfix and OpenDKIM, provisioning DNS records, and setting up the firewall.
*   **Control Plane (`engine/control_plane.py`):** This is the core orchestrator of the SendPower platform. It provides a Flask-based API for triggering email campaigns and manages the entire sending process, from filtering recipients to checking content for spam.
*   **Sender Worker (`engine/sender_worker.py`):** This component is responsible for sending emails. It is a standalone module that can be called directly to send a single email.
*   **Bounce Handler (`engine/bounce_handler.py`):** This script processes email bounces that are piped from Postfix. It parses the bounce messages, identifies the recipient, and records the bounce in a SQLite database.
*   **Unsubscribe Server (`engine/unsubscribe_server.py`):** This component provides a simple HTTP server for handling unsubscribe requests. It marks the unsubscribed email addresses in the database to prevent them from being contacted in the future.
*   **Cloudflare Provisioner (`engine/cf_provisioner.py`):** This script automates the process of provisioning DNS records in Cloudflare. It creates and updates the necessary DMARC records to ensure proper email authentication.
*   **Preflight Checks (`engine/preflight.py`):** This module provides a function for checking the spam score of an email using SpamAssassin. This helps to ensure that the email content is not likely to be flagged as spam by email providers.

### 2.2. Configuration

The entire platform is configured through a single `config.env` file. This file contains all the necessary parameters for deploying and running the platform, including Cloudflare API credentials, domain names, and email sending settings. The use of placeholders (e.g., `${ROOT_DOMAIN}`) in the configuration file allows for easy and consistent configuration.

### 2.3. Data Storage

SendPower uses a simple SQLite database (`data/mailer.db`) to store information about email bounces and unsubscribes. This provides a lightweight and self-contained solution for managing this data.

## 3. End-to-End Logic

The following sections describe the end-to-end logic of the SendPower platform, from deployment to sending an email campaign.

### 3.1. Deployment

The deployment process is initiated by running the `deploy.sh` script. This script performs the following steps:

1.  **Loads Configuration:** Reads the configuration from the `config.env` file.
2.  **Installs Dependencies:** Installs all the necessary packages, including Postfix, OpenDKIM, and Python libraries.
3.  **Configures Postfix:** Configures Postfix as the main MTA, including setting up the mail host, domain, and relay settings.
4.  **Configures OpenDKIM:** Generates DKIM keys and configures OpenDKIM to sign outgoing emails.
5.  **Provisions DNS:** Uses the `cf_provisioner.py` script to create and update the DMARC record in Cloudflare.
6.  **Sets up Firewall:** Configures the firewall to allow traffic on the necessary ports (25, 80, 443).
7.  **Starts Services:** Starts all the necessary services, including Postfix, OpenDKIM, and the unsubscribe server.

### 3.2. Sending an Email Campaign

An email campaign is triggered by sending a POST request to the `/send` endpoint of the Control Plane. The `run.sh` script provides a simple way to do this. The Control Plane then performs the following steps:

1.  **Filters Recipients:** Reads the list of recipients and filters out any that are on the suppression list.
2.  **Performs Preflight Checks:** Uses the `preflight.py` module to check the spam score of the email content.
3.  **Sends Emails:** For each recipient, it calls the `send_email` function in the `sender_worker.py` module to send the email.

### 3.3. Handling Bounces

Email bounces are handled by the `bounce_handler.py` script. This script is configured as a pipe in Postfix, so that all bounce messages are piped to it. The script then parses the bounce message, extracts the recipient's email address, and records the bounce in the SQLite database.

### 3.4. Handling Unsubscribes

Unsubscribe requests are handled by the `unsubscribe_server.py` component. When a user clicks on the unsubscribe link in an email, they are directed to a simple web page that confirms their unsubscription. The server then marks the user's email address as unsubscribed in the SQLite database.

## 4. Conclusion

The SendPower project provides a robust and well-architected solution for self-hosting an email sending platform. Its modular design, centralized configuration, and automated deployment process make it easy to set up and manage. The end-to-end logic is sound and covers all the key aspects of an email sending platform, from sending emails to handling bounces and unsubscribes.