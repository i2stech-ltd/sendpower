#!/usr/bin/env python3
"""Turnkey Mailer interactive setup script.

This script guides the user through the initial setup of the mailer, including
Cloudflare and sender configuration. It then runs the deploy and provisioning
scripts to complete the setup.
"""

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).parent

def get_input(prompt: str, default: str = "") -> str:
    """Get input from the user with an optional default value."""
    return input(f"{prompt} [{default}]: ").strip() or default

def preflight_checks(cf_api_token: str, cf_email: str, cf_api_key: str, root_domain: str) -> str:
    """Run pre-flight checks and retrieve the Cloudflare Zone ID."""
    print("\nRunning pre-flight checks...")

    # Check for sudo privileges
    if subprocess.run(["sudo", "-n", "true"]).returncode != 0:
        print("Error: sudo privileges are required to run this script.", file=sys.stderr)
        sys.exit(1)

    # Check for dependencies
    dependencies = ["python3", "git", "dig", "openssl"]
    for dep in dependencies:
        if subprocess.run(["which", dep]).returncode != 0:
            print(f"Error: {dep} is not installed.", file=sys.stderr)
            sys.exit(1)

    # Validate Cloudflare credentials and get Zone ID
    try:
        import Cloudflare
    except ImportError:
        print("Installing Cloudflare library...")
        subprocess.run(["pip3", "install", "-U", "cloudflare"], check=True)
        import Cloudflare

    if cf_api_token:
        cf = Cloudflare.Cloudflare(token=cf_api_token)
    else:
        cf = Cloudflare.Cloudflare(email=cf_email, key=cf_api_key)

    try:
        params = {'name': root_domain, 'per_page': 1}
        zones = cf.zones.get(params=params)
    except Cloudflare.exceptions.CloudflareAPIError as e:
        print(f"Error connecting to Cloudflare API: {e}", file=sys.stderr)
        sys.exit(1)

    if not zones:
        print(f"Error: Could not find zone for domain '{root_domain}'.", file=sys.stderr)
        print("Please ensure the domain is added to your Cloudflare account.", file=sys.stderr)
        sys.exit(1)

    zone_id = zones[0]['id']
    print(f"Successfully found Zone ID for {root_domain}: {zone_id}")
    print("Pre-flight checks passed.")
    return zone_id

def main():
    """Main setup script."""
    print("Welcome to the Turnkey Mailer setup script!")
    print("This script will guide you through the initial setup of the mailer.")

    # Get Cloudflare configuration
    print("\nCloudflare Authentication")
    print("You can use an API Token (recommended) or your Global API Key and Email.")
    print("Create a token with Zone:Read and DNS:Edit permissions: https://dash.cloudflare.com/profile/api-tokens")
    cf_api_token = get_input("Enter your Cloudflare API token (or leave blank to use Global Key)")
    cf_email = ""
    if not cf_api_token:
        cf_email = get_input("Enter your Cloudflare account email")
        cf_api_key = get_input("Enter your Cloudflare Global API Key")
    else:
        cf_api_key = "" # Ensure api_key is not used if token is present

    root_domain = get_input("Enter your root domain (e.g., example.com)")

    # Run pre-flight checks and get Zone ID
    cf_zone_id = preflight_checks(cf_api_token, cf_email, cf_api_key, root_domain)

    # Get sender configuration
    sender_name = get_input("Enter the sender's name (e.g., Alex from Acme)", "Alex from Acme")
    sender_user = get_input("Enter the sender's email user (e.g., hello)", "hello")
    reply_to = get_input("Enter the reply-to email address", f"support@{root_domain}")

    # Create the config.env file
    config_env = f"""# Turnkey Mailer - single source of truth
CF_API_TOKEN="{cf_api_token}"
CF_ZONE_ID="{cf_zone_id}"
ROOT_DOMAIN="{root_domain}"
SENDING_SUBDOMAIN="m1"
SENDER_NAME="{sender_name}"
SENDER_USER="{sender_user}"
REPLY_TO="{reply_to}"
SUBJECT_LINE="Streamline your email infrastructure"
LIST_ID="{root_domain} Updates <m1.{root_domain}>"
DMARC_POLICY="none"
DMARC_RUA_EMAIL="dmarc@{root_domain}"
TLSRPT_EMAIL="tlsrpt@{root_domain}"
MAX_PER_HOUR="120"
MAX_CONCURRENCY_PER_MX="2"
MIN_SECONDS_BETWEEN_SENDS="2"
JITTER_SECONDS="1"
DRY_RUN="false"
STRICT_PREFLIGHT="true"
ENABLE_MTA_STS="true"
MTA_STS_MODE="testing"
MTA_STS_MAX_AGE="86400"
ENABLE_OBFUSCATION="true"
SUBDOMAIN_ROTATION_THRESHOLD="5000"
SUBDOMAIN_PREFIX="m"
PTR_PROVIDER=""
PTR_API_TOKEN=""
PTR_RECORD_ID=""
DATA_DIR="./data"
LOG_DIR="./logs"
BOUNCE_LISTEN_HOST="0.0.0.0"
BOUNCE_LISTEN_PORT="2525"
UNSUB_HTTP_PORT="8080"
"""
    (ROOT / "config.env").write_text(config_env)

    print("\nConfiguration complete. Running deploy and provisioning scripts...")

    # Run the deploy script
    subprocess.run(["sudo", "./deploy.sh"], check=True)

    # Run the provisioning script
    subprocess.run(["python3", "engine/cf_provisioner.py"], check=True)

    print("\nSetup complete! Your mail server is now ready to use.")

    # Final validation
    print("\nRunning final validation...")
    try:
        subprocess.run(["python3", "engine/sender_worker.py", "--dry-run"], check=True)
    except subprocess.CalledProcessError as e:
        print(f"Error running final validation: {e}", file=sys.stderr)
        sys.exit(1)

    print("Final validation passed. Your mail server is ready to send emails.")

if __name__ == "__main__":
    main()