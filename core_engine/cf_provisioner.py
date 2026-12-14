import os
import sys
import argparse
import requests
import re

# --- Utility Functions ---

def get_env(config_path, name, default=None):
    """Reads a variable from a shell-style config file."""
    try:
        with open(config_path) as f:
            for line in f:
                line = line.strip()
                if not line or line.startswith('#'):
                    continue
                if line.startswith(f"{name}="):
                    value = line.split('=', 1)[1]
                    if '#' in value:
                        value = value.split('#', 1)[0]
                    value = value.strip()
                    if (value.startswith('"') and value.endswith('"')) or (value.startswith("'") and value.endswith("'")):
                        value = value[1:-1]
                    return value
    except FileNotFoundError:
        pass
    return os.getenv(name, default)

def get_dkim_key_content(dkim_path):
    """Extracts the DKIM key from the TXT record file."""
    with open(dkim_path, 'r') as f:
        content = f.read()
        match = re.search(r"\((.*)\)", content, re.DOTALL)
        if match:
            key_parts = match.group(1)
            return key_parts.replace('"', '').replace('\n', '').replace(' ', '')
    raise ValueError(f"Could not parse DKIM key from {dkim_path}")

def get_server_ip():
    """Gets the public IP of the server."""
    try:
        response = requests.get("https://api.ipify.org", timeout=5)
        response.raise_for_status()
        return response.text.strip()
    except requests.RequestException:
        return os.popen("hostname -I | awk '{print $1}'").read().strip()

# --- Cloudflare API Functions ---

class CloudflareManager:
    def __init__(self, api_token, zone_id):
        self.api_token = api_token
        self.zone_id = zone_id
        self.base_url = "https://api.cloudflare.com/client/v4"
        self.headers = {
            "Authorization": f"Bearer {self.api_token}",
            "Content-Type": "application/json"
        }

    def find_record(self, record_type, name):
        url = f"{self.base_url}/zones/{self.zone_id}/dns_records"
        params = {'type': record_type, 'name': name}
        response = requests.get(url, headers=self.headers, params=params)
        response.raise_for_status()
        records = response.json()['result']
        return records[0] if records else None

    def create_record(self, record_type, name, content, ttl=60, proxied=False, priority=None):
        print("  Creating new record...")
        url = f"{self.base_url}/zones/{self.zone_id}/dns_records"
        data = {"type": record_type, "name": name, "content": content, "ttl": ttl}
        if priority is not None:
            data['priority'] = priority
        if record_type in ['A', 'AAAA', 'CNAME']:
            data['proxied'] = proxied
        
        try:
            response = requests.post(url, headers=self.headers, json=data)
            response.raise_for_status()
            print("  Creation successful.")
        except requests.exceptions.HTTPError as e:
            print(f"  API call failed: {e}")

    def update_record(self, record_id, record_type, name, content, ttl=60, proxied=False, priority=None):
        print("  Updating record...")
        url = f"{self.base_url}/zones/{self.zone_id}/dns_records/{record_id}"
        data = {"type": record_type, "name": name, "content": content, "ttl": ttl}
        if priority is not None:
            data['priority'] = priority
        if record_type in ['A', 'AAAA', 'CNAME']:
            data['proxied'] = proxied

        try:
            response = requests.put(url, headers=self.headers, json=data)
            response.raise_for_status()
            print("  Update successful.")
        except requests.exceptions.HTTPError as e:
            print(f"  API call failed: {e}")

    def ensure_record(self, record_type, name, content, priority=None, proxied=None):
        existing_record = self.find_record(record_type, name)
        if existing_record:
            update_needed = False
            if existing_record['content'] != content: update_needed = True
            if priority is not None and existing_record.get('priority') != priority: update_needed = True
            if proxied is not None and existing_record.get('proxied') != proxied: update_needed = True
            
            if update_needed:
                self.update_record(existing_record['id'], record_type, name, content, priority=priority, proxied=proxied if proxied is not None else False)
            else:
                print("  No changes needed.")
        else:
            self.create_record(record_type, name, content, priority=priority, proxied=proxied if proxied is not None else False)

    def main(self):
        config_path = '/opt/turnkey-mailer/config.env'
        print(f"Reading configuration from {config_path}...")
        
        self.root_domain = get_env(config_path, 'ROOT_DOMAIN')
        self.server_ip = get_env(config_path, 'SERVER_IP') or get_server_ip()
        
        print(f"Provisioning DNS records for {self.root_domain}...")

        print(f"- Ensuring A record for mail.{self.root_domain}...")
        self.ensure_record('A', f"mail.{self.root_domain}", self.server_ip, proxied=False)
        
        print(f"- Ensuring MX record for {self.root_domain}...")
        self.ensure_record('MX', self.root_domain, f"mail.{self.root_domain}", priority=10)

        spf_record = get_env(config_path, 'SPF_RECORD')
        if spf_record:
            print(f"- Ensuring TXT record for {self.root_domain}...")
            self.ensure_record('TXT', self.root_domain, spf_record)

        dkim_path = f"/etc/opendkim/keys/{self.root_domain}/default.txt"
        try:
            dkim_key = get_dkim_key_content(dkim_path)
            print(f"- Ensuring TXT record for default._domainkey.{self.root_domain}...")
            self.ensure_record('TXT', f"default._domainkey.{self.root_domain}", dkim_key)
        except (FileNotFoundError, ValueError) as e:
            print(f"  Could not process DKIM record: {e}")

        dmarc_record = get_env(config_path, 'DMARC_RECORD')
        if dmarc_record:
            print(f"- Ensuring TXT record for _dmarc.{self.root_domain}...")
            self.ensure_record('TXT', f"_dmarc.{self.root_domain}", dmarc_record)

        print("\nProvisioning MTA-STS records...")
        mta_sts_id = get_env(config_path, 'MTA_STS_ID')
        self.ensure_record('TXT', f"_mta-sts.{self.root_domain}", f"v=STSv1; id={mta_sts_id}")
        print(f"- Ensuring A record for mta-sts.{self.root_domain}...")
        self.ensure_record('A', f"mta-sts.{self.root_domain}", self.server_ip, proxied=False)

        print("\nProvisioning TLS-RPT record...")
        tls_rpt_record = get_env(config_path, 'TLS_RPT_RECORD')
        if tls_rpt_record:
            self.ensure_record('TXT', f"_smtp._tls.{self.root_domain}", tls_rpt_record)

        bimi_logo_url = get_env(config_path, 'BIMI_LOGO_URL')
        if bimi_logo_url:
            print("\nProvisioning BIMI record...")
            bimi_record = f"v=BIMI1; l={bimi_logo_url};"
            self.ensure_record('TXT', f"default._bimi.{self.root_domain}", bimi_record)
        else:
            print("\nSkipping BIMI provisioning (BIMI_LOGO_URL not set).")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Cloudflare DNS Provisioner")
    parser.add_argument('--token', required=True, help='Cloudflare API Token')
    parser.add_argument('--zone-id', required=True, help='Cloudflare Zone ID')
    parser.add_argument('--test-run', action='store_true', help='Run in test mode without making changes.')
    args = parser.parse_args()

    manager = CloudflareManager(api_token=args.token, zone_id=args.zone_id)

    if args.test_run:
        print("\n--- Running in Test Mode ---")
        try:
            # A simple, harmless API call to verify credentials and connectivity
            print("  Attempting to connect to Cloudflare API...")
            manager.find_record('A', 'a.nonexistent.record.for.testing')
            print("✅ Test connection to Cloudflare API successful.")
            print("--- Test Mode Complete ---\n")
            sys.exit(0)
        except Exception as e:
            print(f"❌ Test connection to Cloudflare API failed: {e}")
            sys.exit(1)
    
    print("\n--- Cloudflare DNS Provisioner ---\n")
    manager.main()
    print("\n--- DNS Provisioning Complete ---\n")