#!/usr/bin/env python3

"""
Cloudflare Management Module

This script is responsible for all interactions with the Cloudflare API.
It will handle the automatic creation and validation of all necessary DNS records
for high-volume email delivery, including SPF, DKIM, and DMARC.
"""

import os
import sys
import requests

from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import rsa


# Add the project root to the Python path
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.append(ROOT)

from engine.common import get_public_ip


class CloudflareManager:
    """Manages DNS records via the Cloudflare API."""

    def __init__(self, api_token: str, zone_name: str):
        if not api_token or not zone_name:
            raise ValueError("Cloudflare API token and zone name are required.")
        self.api_token = api_token
        self.zone_name = zone_name
        self.base_url = "https://api.cloudflare.com/client/v4"
        self.headers = {
            "Authorization": f"Bearer {self.api_token}",
            "Content-Type": "application/json",
        }
        self.zone_id = self._get_zone_id()

    def _get_zone_id(self) -> str:
        """Fetches the Zone ID for the given zone name."""
        print(f"Fetching Zone ID for \"{self.zone_name}\"...")
        url = f"{self.base_url}/zones?name={self.zone_name}"
        response = requests.get(url, headers=self.headers)
        response.raise_for_status()
        data = response.json()
        if not data.get("result"):
            raise Exception(f"Could not find zone: {self.zone_name}")
        print("Zone ID fetched successfully.")
        return data["result"][0]["id"]

    def configure_all_records(self):
        """Public method to orchestrate the configuration of all DNS records."""
        print("Starting automatic DNS configuration...")
        self.configure_spf_record()
        self.configure_dkim_record()
        self.configure_dmarc_record()
        print("\nDNS configuration complete.")

    def configure_spf_record(self):
        """Configures the SPF record to authorize the server's public IP."""
        # This function now supports a pool of IPs defined in the config.env
        print("\n--- Configuring SPF Record ---")

        sending_ips_str = os.getenv("SENDING_IPS")
        if sending_ips_str:
            # We have a pool of IPs defined
            all_ips = [ip.strip() for ip in sending_ips_str.split(",")]
            print(f"Found IP Pool in config.env: {all_ips}")
        else:
            # Fallback to the server's single public IP
            print("No IP Pool found in config.env, falling back to server's public IP.")
            public_ip = get_public_ip()
            if not public_ip:
                print("[ERROR] Could not determine public IP address. Skipping SPF configuration.")
                return
            all_ips = [public_ip]

        # Construct the SPF record content
        spf_parts = [f"ip4:{ip}" for ip in all_ips]
        record_content = f"v=spf1 {' '.join(spf_parts)} -all"

        record_name = self.zone_name
        record_type = "TXT"

        self._upsert_dns_record(name=record_name, type=record_type, content=record_content)

        self._upsert_dns_record(name=record_name, type=record_type, content=record_content)

    def configure_dkim_record(self, selector: str = "default"):
        """Generates DKIM keys and configures the DKIM record."""
        print("\n--- Configuring DKIM Record ---")
        # 1. Generate RSA keys
        private_key = rsa.generate_private_key(
            public_exponent=65537,
            key_size=2048,
        )
        public_key = private_key.public_key()

        # 2. Save private key
        keys_dir = ROOT / "dkim_keys"
        keys_dir.mkdir(exist_ok=True)
        private_key_path = keys_dir / f"{self.zone_name}.private"
        with open(private_key_path, "wb") as f:
            f.write(private_key.private_bytes(
                encoding=serialization.Encoding.PEM,
                format=serialization.PrivateFormat.PKCS8,
                encryption_algorithm=serialization.NoEncryption()
            ))
        print(f"Private key saved to: {private_key_path}")

        # 3. Format public key for DNS
        public_key_pem = public_key.public_bytes(
            encoding=serialization.Encoding.PEM,
            format=serialization.PublicFormat.SubjectPublicKeyInfo
        ).decode("utf-8")
        public_key_b64 = "".join(public_key_pem.split('\n')[1:-2])

        # 4. Upsert DNS record
        record_name = f"{selector}._domainkey.{self.zone_name}"
        record_type = "TXT"
        record_content = f"v=DKIM1; k=rsa; p={public_key_b64}"
        self._upsert_dns_record(name=record_name, type=record_type, content=record_content)

    def configure_dmarc_record(self):
        """Configures the DMARC record."""
        print("\n--- Configuring DMARC Record ---")
        record_name = f"_dmarc.{self.zone_name}"
        record_type = "TXT"
        # Start with a monitoring policy (p=none)
        record_content = f"v=DMARC1; p=none; rua=mailto:dmarc-reports@{self.zone_name}; sp=none"
        self._upsert_dns_record(name=record_name, type=record_type, content=record_content)

    def _upsert_dns_record(self, name: str, type: str, content: str, ttl: int = 3600):
        """Create or update a DNS record (Upsert)."""
        print(f"Ensuring {type} record \"{name}\" is set to \"{content}\"...")
        # First, find if the record already exists
        url = f"{self.base_url}/zones/{self.zone_id}/dns_records?type={type}&name={name}"
        response = requests.get(url, headers=self.headers)
        response.raise_for_status()
        records = response.json()["result"]

        payload = {
            "type": type,
            "name": name,
            "content": content,
            "ttl": ttl,
            "proxied": False,
        }

        if records:  # Record exists, let's update it
            record_id = records[0]["id"]
            if records[0]["content"] == content:
                print(f"Record is already up to date.")
                return

            print(f"Record exists, updating...")
            url = f"{self.base_url}/zones/{self.zone_id}/dns_records/{record_id}"
            response = requests.put(url, headers=self.headers, json=payload)
        else:  # Record does not exist, let's create it
            print(f"Record does not exist, creating...")
            url = f"{self.base_url}/zones/{self.zone_id}/dns_records"
            response = requests.post(url, headers=self.headers, json=payload)

        if response.status_code in [200, 201]:
            print("Record configured successfully.")
        else:
            print(f"[ERROR] Failed to configure record: {response.text}")
        response.raise_for_status()


if __name__ == "__main__":
    from dotenv import load_dotenv
    load_dotenv(ROOT / "config.env")

    cf_token = os.getenv("CLOUDFLARE_API_TOKEN")
    cf_zone = os.getenv("CLOUDFLARE_ZONE_NAME")

    if not cf_token or not cf_zone:
        print("[ERROR] CLOUDFLARE_API_TOKEN and CLOUDFLARE_ZONE_NAME must be set in config.env")
        sys.exit(1)

    manager = CloudflareManager(api_token=cf_token, zone_name=cf_zone)
    manager.configure_all_records()