#!/bin/bash

# SendPower SOTA - Zero-Touch Deployment Script
# This script is the single command to deploy the entire platform.

set -e # Exit immediately if a command exits with a non-zero status.

# --- Phase 1: Pre-flight Checks & User Input ---
echo "[INFO] [PHASE 1/5] Starting SendPower Deployment..."

if [ "$(id -u)" -ne 0 ]; then
  echo "[ERROR] This script must be run as root. Please use sudo." >&2
  exit 1
fi

read -p "Please enter your sending domain (e.g., my-awesome-domain.com): " DOMAIN_NAME

if [ -z "$DOMAIN_NAME" ]; then
  echo "[ERROR] Domain name cannot be empty." >&2
  exit 1
fi

# --- Phase 2: System & Frontend Build ---
echo "[INFO] [PHASE 2/5] Installing system dependencies and building frontend..."

# Update package lists and install core dependencies
apt-get update
apt-get install -y python3-pip python3-venv curl git jq

# Build the frontend
# We need Node.js and npm to do this.
if ! command -v npm &> /dev/null
then
    echo "[INFO] Node.js/npm not found. Installing..."
    curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
    apt-get install -y nodejs
fi

# Install frontend dependencies and run the build
cd /root/sendpower/frontend
npm install
npm run build
cd /root/sendpower

# --- Phase 3: Execute Core Deployment ---
# This is the logic from our previous deploy.sh script, now parameterized.
echo "[INFO] [PHASE 3/5] Executing core server deployment..."

# Decommission Postfix
apt-get purge -y postfix || echo "[INFO] Postfix not found, skipping purge."

# Install KumoMTA
curl -fsSL https://openrepo.kumomta.com/kumomta-ubuntu-22/public.gpg | gpg --yes --dearmor -o /usr/share/keyrings/kumomta.gpg
echo "deb [signed-by=/usr/share/keyrings/kumomta.gpg] https://openrepo.kumomta.com/kumomta-ubuntu-22 stable" > /etc/apt/sources.list.d/kumomta.list
apt-get update
apt-get install -y kumomta

# --- Phase 4: Application & Policy Configuration ---
echo "[INFO] [PHASE 4/5] Configuring SendPower application and MTA policies..."

# Setup Python environment
python3 -m venv /opt/sendpower-venv
source /opt/sendpower-venv/bin/activate
pip install -r /root/sendpower/requirements.txt

# Deploy Systemd service
cp /root/sendpower/sendpower.service /etc/systemd/system/
systemctl daemon-reload

# Deploy KumoMTA policies
cp -r /root/sendpower/kumo_policy/* /opt/kumomta/etc/policy/

# --- Phase 5: Finalization & DNS Configuration ---
echo "[INFO] [PHASE 5/5] Finalizing setup and configuring DNS..."

SELECTOR="kumo1"
SERVER_IP=$(curl -s ifconfig.me)

# Generate DKIM key
/opt/kumomta/sbin/kumo-cli dkim-create-key --domain "$DOMAIN_NAME" --selector "$SELECTOR"
DKIM_PUBLIC_KEY=$(cat "/opt/kumomta/etc/dkim/$DOMAIN_NAME/$SELECTOR.pub")

# Create the DKIM signing policy dynamically
cat <<EOF > /opt/kumomta/etc/policy/dkim.lua
kumo.on('dkim_sign', function(msg)
  msg:dkim_sign(kumo.dkim.rsa_sha256_signer {
    domain = '$DOMAIN_NAME',
    selector = '$SELECTOR',
    private_key = '/opt/kumomta/etc/dkim/$DOMAIN_NAME/$SELECTOR.key',
  })
end)
EOF

# Start services
systemctl enable --now kumomta
systemctl enable --now sendpower.service

# --- DNS Configuration ---
read -p "Do you want to automatically configure DNS via Cloudflare API? (y/n): " USE_CLOUDFLARE

if [[ "$USE_CLOUDFLARE" == "y" || "$USE_CLOUDFLARE" == "Y" ]]; then
    read -p "Please enter your Cloudflare Zone ID: " CF_ZONE_ID
    read -s -p "Please enter your Cloudflare API Token: " CF_API_TOKEN
    echo ""

    if [ -z "$CF_ZONE_ID" ] || [ -z "$CF_API_TOKEN" ]; then
        echo "[WARNING] Cloudflare credentials not provided. Skipping automatic DNS configuration."
        USE_CLOUDFLARE="n"
    fi
fi

create_cloudflare_record() {
    TYPE=$1
    NAME=$2
    CONTENT=$3
    
    echo "[INFO] Creating Cloudflare DNS record: $TYPE $NAME"
    
    DATA=$(cat <<EOF
{
  "type": "$TYPE",
  "name": "$NAME",
  "content": "$CONTENT",
  "ttl": 3600,
  "proxied": false
}
EOF
)

    RESPONSE=$(curl -s -X POST "https://api.cloudflare.com/client/v4/zones/$CF_ZONE_ID/dns_records" \
         -H "Authorization: Bearer $CF_API_TOKEN" \
         -H "Content-Type: application/json" \
         --data "$DATA")

    if [[ $(echo "$RESPONSE" | jq -r .success) == "true" ]]; then
        echo "[SUCCESS] Successfully created $TYPE record for $NAME"
    else
        ERROR_MSG=$(echo "$RESPONSE" | jq -r '.errors[0].message')
        echo "[ERROR] Failed to create $TYPE record for $NAME: $ERROR_MSG"
    fi
}

if [[ "$USE_CLOUDFLARE" == "y" || "$USE_CLOUDFLARE" == "Y" ]]; then
    echo "[INFO] Starting Cloudflare DNS configuration..."
    create_cloudflare_record "A" "mail" "$SERVER_IP"
    create_cloudflare_record "TXT" "@" "v=spf1 a:mail.$DOMAIN_NAME -all"
    create_cloudflare_record "TXT" "_dmarc" "v=DMARC1; p=quarantine; rua=mailto:dmarc-reports@$DOMAIN_NAME"
    create_cloudflare_record "TXT" "$SELECTOR._domainkey" "v=DKIM1; k=rsa; p=$DKIM_PUBLIC_KEY"
    
    echo "----------------------------------------------------------------------"
    echo "[SUCCESS] Cloudflare DNS configuration is complete!"
    echo "ACTION REQUIRED: Please set the PTR Record (Reverse DNS) with your VPS provider."
    echo "   Set the reverse DNS for $SERVER_IP to: mail.$DOMAIN_NAME"
    echo "----------------------------------------------------------------------"

else
    # Display the DNS checklist
    echo "----------------------------------------------------------------------"
    echo "[SUCCESS] Deployment is complete!"
    echo "ACTION REQUIRED: Please add the following DNS records at your registrar."
    echo "----------------------------------------------------------------------"
    echo "1. A Record:"
    echo "   Host: mail" 
    echo "   Value: $SERVER_IP"

    echo "\\n2. PTR Record (Reverse DNS):"
    echo "   Contact your VPS provider to set the reverse DNS for $SERVER_IP to: mail.$DOMAIN_NAME"

    echo "\\n3. SPF Record:"
    echo "   Host: @ (or $DOMAIN_NAME)"
    echo "   Type: TXT"
    echo "   Value: \\"v=spf1 a:mail.$DOMAIN_NAME -all\\""

    echo "\\n4. DMARC Record:"
    echo "   Host: _dmarc"
    echo "   Type: TXT"
    echo "   Value: \\"v=DMARC1; p=quarantine; rua=mailto:dmarc-reports@$DOMAIN_NAME\\""

    echo "\\n5. DKIM Record:"
    echo "   Host: $SELECTOR._domainkey"
    echo "   Type: TXT"
    echo "   Value: \\"v=DKIM1; k=rsa; p=$DKIM_PUBLIC_KEY\\""
    echo "----------------------------------------------------------------------"
fi

echo "After adding DNS records, run the smoke test: /root/sendpower/run_smoke_test.sh"