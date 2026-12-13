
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
                    
                    # 1. Remove comments
                    if '#' in value:
                        value = value.split('#', 1)[0]
                    
                    # 2. Strip whitespace
                    value = value.strip()
                    
                    # 3. Remove surrounding quotes
                    if (value.startswith('"') and value.endswith('"')) or (value.startswith("'") and value.endswith("'")):
                        value = value[1:-1]
                        
                    return value
    except FileNotFoundError:
        pass # Fallback to os.getenv
    return os.getenv(name, default)

def get_dkim_key_content(dkim_path):
    """Extracts the DKIM key from the TXT record file."""
    with open(dkim_path, 'r') as f:
        content = f.read()
        # Find the content within the parentheses.
        match = re.search(r"\((.*)\)", content, re.DOTALL)
        if match:
            # The content is in group 1.
            # Remove newlines, quotes, and spaces from the captured content to assemble the final key.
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
        # Fallback for environments where ipify might be blocked
        return os.popen("hostname -I | awk '{print $1}'").read().strip()

# --- Cloudflare API Functions ---

class CloudflareManager:
    def __init__(self, api_token, zone_id):
        self.api_token = api_token
        self.zone_id = zone_id
        self.base_url = f"https://api.cloudflare.com/client/v4/zones/{self.zone_id}/dns_records"
        self.headers = {
            "Authorization": f"Bearer {self.api_token}",
            "Content-Type": "application/json",
        }

    def get_existing_record(self, record_type, name):
        """Fetches an existing DNS record."""
        try:
            response = requests.get(self.base_url, headers=self.headers, params={"type": record_type, "name": name})
            response.raise_for_status()
            records = response.json().get("result", [])
            return records[0] if records else None
        except requests.RequestException as e:
            print(f"  {C_RED}Error fetching DNS record {name}: {e}{C_RESET}", file=sys.stderr)
            return None

    def upsert_record(self, record_type, name, content, ttl=3600, proxied=False):
        """Creates or updates a DNS record."""
        print(f"- Ensuring {record_type} record for {C_WHITE}{name}{C_RESET}...")
        existing_record = self.get_existing_record(record_type, name)
        
        data = {
            "type": record_type,
            "name": name,
            "content": content,
            "ttl": ttl,
        }
        # Mail-related records must not be proxied. This script only handles mail records,
        # so we explicitly disable proxying for record types that support it.
        if record_type in ['A', 'AAAA', 'CNAME']:
             data['proxied'] = False

        try:
            if existing_record:
                record_id = existing_record["id"]
                if existing_record["content"] != content:
                    print(f"  Updating record...")
                    response = requests.put(f"{self.base_url}/{record_id}", headers=self.headers, json=data)
                    response.raise_for_status()
                    print(f"  {C_GREEN}Update successful.{C_RESET}")
                else:
                    print(f"  No changes needed.")
            else:
                print(f"  Creating new record...")
                response = requests.post(self.base_url, headers=self.headers, json=data)
                response.raise_for_status()
                print(f"  {C_GREEN}Creation successful.{C_RESET}")
        except requests.RequestException as e:
            error_data = e.response.json() if e.response else str(e)
            print(f"  {C_RED}API call failed: {error_data}{C_RESET}", file=sys.stderr)


# --- Main Execution ---

def main():
    global C_BLUE, C_GREEN, C_RED, C_YELLOW, C_CYAN, C_RESET, C_WHITE
    # Define colors for output
    C_BLUE="\033[1;34m"
    C_GREEN="\033[1;32m"
    C_RED="\033[1;31m"
    C_YELLOW="\033[1;33m"
    C_CYAN="\033[1;36m"
    C_RESET="\033[0m"
    C_WHITE="\033[1;37m"

    parser = argparse.ArgumentParser(description="Provision DNS records on Cloudflare for Turnkey Mailer.")
    parser.add_argument("--config", default="/opt/turnkey-mailer/config.env", help="Path to the configuration file.")
    args = parser.parse_args()

    print(f"\n{C_BLUE}--- Cloudflare DNS Provisioner ---{C_RESET}")

    # --- Read Configuration ---
    print(f"\n{C_CYAN}Reading configuration from {args.config}...{C_RESET}")
    
    # Essential Config
    cf_api_token = get_env(args.config, "CF_API_TOKEN")
    cf_zone_id = get_env(args.config, "CF_ZONE_ID")
    root_domain = get_env(args.config, "ROOT_DOMAIN")
    sending_subdomain = get_env(args.config, "SENDING_SUBDOMAIN")
    
    # DNS Record Config
    dmarc_rua_email = get_env(args.config, "DMARC_RUA_EMAIL", f"postmaster@{root_domain}")
    enable_mta_sts = get_env(args.config, "ENABLE_MTA_STS", "true").lower() == "true"
    enable_tls_rpt = get_env(args.config, "ENABLE_TLS_RPT", "true").lower() == "true"
    tls_rpt_email = get_env(args.config, "TLS_RPT_EMAIL", dmarc_rua_email)
    bimi_logo_url = get_env(args.config, "BIMI_LOGO_URL")
    bimi_vmc_url = get_env(args.config, "BIMI_VMC_URL")

    if not all([cf_api_token, cf_zone_id, root_domain]):
        print(f"{C_RED}Error: CF_API_TOKEN, CF_ZONE_ID, and ROOT_DOMAIN must be set in {args.config}{C_RESET}", file=sys.stderr)
        sys.exit(1)

    # --- Calculate Hostnames & Values ---
    send_domain = f"{sending_subdomain}.{root_domain}" if sending_subdomain else root_domain
    mail_host = f"mail.{send_domain}"
    server_ip = get_server_ip()
    
    # DKIM
    dkim_selector = "default"
    dkim_record_name = f"{dkim_selector}._domainkey.{send_domain}"
    try:
        dkim_key_txt_path = f"/etc/opendkim/keys/{send_domain}/{dkim_selector}.txt"
        dkim_p_value = get_dkim_key_content(dkim_key_txt_path)
        dkim_record_content = f"v=DKIM1; k=rsa; p={dkim_p_value}"
    except (FileNotFoundError, ValueError) as e:
        print(f"{C_RED}Error processing DKIM key: {e}{C_RESET}", file=sys.stderr)
        print(f"{C_YELLOW}Please ensure OpenDKIM has been configured and the key exists at {dkim_key_txt_path}{C_RESET}", file=sys.stderr)
        sys.exit(1)

    # Other DNS records
    spf_record_content = f"v=spf1 mx a:{mail_host} -all"
    dmarc_record_content = f"v=DMARC1; p=quarantine; rua=mailto:{dmarc_rua_email}; ruf=mailto:{dmarc_rua_email}; fo=1"
    mta_sts_record_content = f"v=STSv1; id={os.popen('date +%s').read().strip()}"
    tls_rpt_record_content = f"v=TLSRPTv1; rua=mailto:{tls_rpt_email}"
    bimi_record_content = None
    if bimi_logo_url:
        a_param = f"a={bimi_vmc_url};" if bimi_vmc_url else "a=;"
        bimi_record_content = f"v=BIMI1; l={bimi_logo_url}; {a_param}"

    # --- Initialize API Manager ---
    cf = CloudflareManager(cf_api_token, cf_zone_id)

    # --- Upsert Records ---
    print(f"\n{C_CYAN}Provisioning DNS records for {C_WHITE}{root_domain}{C_RESET}...")
    
    # Core Mail Records
    cf.upsert_record("A", mail_host, server_ip)
    cf.upsert_record("MX", send_domain, f"10 {mail_host}")
    cf.upsert_record("TXT", send_domain, spf_record_content)
    cf.upsert_record("TXT", dkim_record_name, dkim_record_content)
    cf.upsert_record("TXT", f"_dmarc.{send_domain}", dmarc_record_content)

    # MTA-STS Records
    if enable_mta_sts:
        print(f"\n{C_CYAN}Provisioning MTA-STS records...{C_RESET}")
        cf.upsert_record("TXT", f"_mta-sts.{send_domain}", mta_sts_record_content)
        # The mta-sts host needs an A record pointing to the server IP to serve the policy file via HTTPS
        cf.upsert_record("A", f"mta-sts.{send_domain}", server_ip)
    else:
        print(f"\n{C_YELLOW}Skipping MTA-STS provisioning (disabled in config).{C_RESET}")

    # TLS-RPT Record
    if enable_tls_rpt:
        print(f"\n{C_CYAN}Provisioning TLS-RPT record...{C_RESET}")
        cf.upsert_record("TXT", f"_smtp._tls.{send_domain}", tls_rpt_record_content)
    else:
        print(f"\n{C_YELLOW}Skipping TLS-RPT provisioning (disabled in config).{C_RESET}")

    # BIMI Record
    if bimi_record_content:
        print(f"\n{C_CYAN}Provisioning BIMI record...{C_RESET}")
        cf.upsert_record("TXT", f"default._bimi.{send_domain}", bimi_record_content)
    else:
        print(f"\n{C_YELLOW}Skipping BIMI provisioning (BIMI_LOGO_URL not set).{C_RESET}")

    print(f"\n{C_GREEN}--- DNS Provisioning Complete ---{C_RESET}\n")

if __name__ == "__main__":
    main()