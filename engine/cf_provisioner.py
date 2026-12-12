import os
import sys
import argparse
import requests

def get_env(config_path, name, default=None):
    with open(config_path) as f:
        for line in f:
            if line.startswith(f"{name}="):
                return line.strip().split('=', 1)[1].strip('"\'')
    return os.getenv(name, default)

def get_dkim_key(dkim_path):
    with open(dkim_path) as f:
        return f.read()

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--config", default="/opt/turnkey-mailer/config.env")
    parser.add_argument("--preflight-only", action="store_true")
    args = parser.parse_args()

    # Read config
    cf_api_token = get_env(args.config, "CF_API_TOKEN")
    cf_zone_id = get_env(args.config, "CF_ZONE_ID")
    root_domain = get_env(args.config, "ROOT_DOMAIN")
    sending_subdomain = get_env(args.config, "SENDING_SUBDOMAIN")
    dmarc_policy = get_env(args.config, "DMARC_POLICY", "none")
    dmarc_rua_email = get_env(args.config, "DMARC_RUA_EMAIL", f"dmarc@{root_domain}")

    if sending_subdomain:
        send_domain = f"{sending_subdomain}.{root_domain}"
    else:
        send_domain = root_domain

    dkim_key_path = f"/etc/opendkim/keys/{send_domain}/default.txt"
    dkim_key = get_dkim_key(dkim_key_path)

    # Cloudflare API setup
    headers = {
        "Authorization": f"Bearer {cf_api_token}",
        "Content-Type": "application/json",
    }

    # --- DMARC Record ---
    dmarc_record_name = f"_dmarc.{send_domain}"
    dmarc_record_content = f"v=DMARC1; p={dmarc_policy}; rua=mailto:{dmarc_rua_email};"
    
    # Check if DMARC record exists
    response = requests.get(f"https://api.cloudflare.com/client/v4/zones/{cf_zone_id}/dns_records?name={dmarc_record_name}", headers=headers)
    records = response.json()["result"]

    if records:
        record_id = records[0]["id"]
        print(f"Updating DMARC record for {send_domain}")
        requests.put(f"https://api.cloudflare.com/client/v4/zones/{cf_zone_id}/dns_records/{record_id}", headers=headers, json={
            "type": "TXT",
            "name": dmarc_record_name,
            "content": dmarc_record_content,
            "ttl": 3600,
        })
    else:
        print(f"Creating DMARC record for {send_domain}")
        requests.post(f"https://api.cloudflare.com/client/v4/zones/{cf_zone_id}/dns_records", headers=headers, json={
            "type": "TXT",
            "name": dmarc_record_name,
            "content": dmarc_record_content,
            "ttl": 3600,
        })

if __name__ == "__main__":
    main()