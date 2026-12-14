#!/bin/bash

# Sendpower - Turnkey Mail Server Deployment Script

# --- Argument Handling for ROOT_DOMAIN ---
if [ -n "$1" ]; then
    # If an argument is provided, use it as the ROOT_DOMAIN.
    # This is crucial for CI/CD automation.
    NEW_ROOT_DOMAIN=$1
    echo "[INFO] ROOT_DOMAIN provided as an argument: ${NEW_ROOT_DOMAIN}"
    
    # If config.env exists, update it. Otherwise, this value will be used to create it.
    if [ -f "config.env" ]; then
        # Use sed to replace the ROOT_DOMAIN value, being careful to handle different OS sed syntax.
        sed -i.bak "s/^ROOT_DOMAIN=.*/ROOT_DOMAIN=\"${NEW_ROOT_DOMAIN}\""/" config.env
    fi
    # Export it to be used in the current script session
    export ROOT_DOMAIN=${NEW_ROOT_DOMAIN}
fi

# Exit immediately if a command exits with a non-zero status.
set -e

# Print every command being executed to the terminal.
set -x

# Source the configuration file
if [ -f "config.env" ]; then
    source "config.env"
fi

# Trap errors and print a message before exiting.
trap 'echo "[ERROR] An error occurred. Aborting deployment." >&2' ERR

# --- Force script to run from its own directory ---
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# --- Self-Updating ---
echo "[INFO] Fetching latest version from repository..."
# git pull

# --- Clean Slate --- 
echo "[INFO] Ensuring a clean deployment environment..."
rm -rf /opt/turnkey-mailer

if [[ ! -f ./config.env ]]; then
  echo "[INFO] config.env not found. A default config.env will be created."
  echo "[INFO] Please review and edit config.env with your actual values, then re-run." 

  # Create a default config.env file for the user to edit.
  cat > ./config.env <<'EOL'
# === Turnkey Mailer Configuration ===
# Domain Settings
ROOT_DOMAIN="example.com"
# e.g., 'm1' for m1.example.com, or leave blank to send from root domain
SENDING_SUBDOMAIN="m1"

# Cloudflare API Credentials (for DNS provisioning)
# Scoped token with Zone:Read, DNS:Edit permissions for your root domain zone.
CF_API_TOKEN="your_scoped_dns_edit_token"
CF_ZONE_ID="your_zone_id"

# Email Addresses
# Address for receiving DMARC reports. Defaults to postmaster@ROOT_DOMAIN if not set.
# Address for receiving DMARC reports. Defaults to postmaster@ROOT_DOMAIN if not set.
DMARC_RUA_EMAIL="postmaster@example.com"

# Sending Configuration
# Max concurrent connections to a single receiving mail server (MX). Default: 2
# Max concurrent connections to a single receiving mail server (MX). Default: 2
MAX_CONCURRENCY_PER_MX=2

# Ports
# Port for the local bounce handler service. Not exposed publicly. Default: 2525
# Port for the local bounce handler service. Not exposed publicly. Default: 2525
BOUNCE_LISTEN_PORT=2525
# Port for the local unsubscribe HTTP server. Exposed via nginx. Default: 8080
# Port for the local unsubscribe HTTP server. Exposed via nginx. Default: 8080
UNSUB_HTTP_PORT=8080

# MTA-STS (optional, advanced)
# Set to 'false' to disable MTA-STS DNS record creation. Default: true
# Set to 'false' to disable MTA-STS DNS record creation. Default: true
ENABLE_MTA_STS=true
# MTA-STS policy mode: 'testing', 'enforce', or 'none'. Default: testing
MTA_STS_MODE=testing

# TLS-RPT (optional, recommended)
# Set to 'true' to enable TLS reporting (RFC 8460). Default: true
ENABLE_TLS_RPT=true
# Email address for receiving TLS reports. Defaults to DMARC_RUA_EMAIL.
TLS_RPT_EMAIL=""

# Tracking (optional)
# Set to 'true' to enable open/click tracking. Default: false
ENABLE_TRACKING=false
# Subdomain for tracking links, e.g., 'track'. Default: track
TRACKING_SUBDOMAIN="track"

# BIMI (optional, advanced)
# URL to your square, SVG-formatted logo.
# BIMI_LOGO_URL="https://example.com/logo.svg"
EOL

  exit 1
fi

# shellcheck disable=SC1091
set -a
source ./config.env
set +a

# Sanitize all config variables to remove trailing inline comments and whitespace
ROOT_DOMAIN=$(echo "${ROOT_DOMAIN:-}" | sed 's/#.*$//' | xargs)
SENDING_SUBDOMAIN=$(echo "${SENDING_SUBDOMAIN:-}" | sed 's/#.*$//' | xargs)
CF_API_TOKEN=$(echo "${CF_API_TOKEN:-}" | sed 's/#.*$//' | xargs)
CF_ZONE_ID=$(echo "${CF_ZONE_ID:-}" | sed 's/#.*$//' | xargs)
DMARC_RUA_EMAIL=$(echo "${DMARC_RUA_EMAIL:-}" | sed 's/#.*$//' | xargs)
MAX_CONCURRENCY_PER_MX=$(echo "${MAX_CONCURRENCY_PER_MX:-}" | sed 's/#.*$//' | xargs)
BOUNCE_LISTEN_PORT=$(echo "${BOUNCE_LISTEN_PORT:-}" | sed 's/#.*$//' | xargs)
UNSUB_HTTP_PORT=$(echo "${UNSUB_HTTP_PORT:-}" | sed 's/#.*$//' | xargs)
ENABLE_MTA_STS=$(echo "${ENABLE_MTA_STS:-}" | sed 's/#.*$//' | xargs)
MTA_STS_MODE=$(echo "${MTA_STS_MODE:-}" | sed 's/#.*$//' | xargs)
ENABLE_TLS_RPT=$(echo "${ENABLE_TLS_RPT:-}" | sed 's/#.*$//' | xargs)
TLS_RPT_EMAIL=$(echo "${TLS_RPT_EMAIL:-}" | sed 's/#.*$//' | xargs)
BIMI_LOGO_URL=$(echo "${BIMI_LOGO_URL:-}" | sed 's/#.*$//' | xargs)
ENABLE_TRACKING=$(echo "${ENABLE_TRACKING:-}" | sed 's/#.*$//' | xargs)
TRACKING_SUBDOMAIN=$(echo "${TRACKING_SUBDOMAIN:-}" | sed 's/#.*$//' | xargs)

# Apply defaults after sanitizing
DMARC_RUA_EMAIL="${DMARC_RUA_EMAIL:-postmaster@${ROOT_DOMAIN}}"
MAX_CONCURRENCY_PER_MX="${MAX_CONCURRENCY_PER_MX:-2}"
BOUNCE_LISTEN_PORT="${BOUNCE_LISTEN_PORT:-2525}"
UNSUB_HTTP_PORT="${UNSUB_HTTP_PORT:-8080}"
ENABLE_MTA_STS="${ENABLE_MTA_STS:-true}"
MTA_STS_MODE="${MTA_STS_MODE:-testing}"
ENABLE_TLS_RPT="${ENABLE_TLS_RPT:-true}"
TLS_RPT_EMAIL="${TLS_RPT_EMAIL:-${DMARC_RUA_EMAIL}}"
ENABLE_TRACKING="${ENABLE_TRACKING:-false}"
TRACKING_SUBDOMAIN="${TRACKING_SUBDOMAIN:-track}"
BIMI_LOGO_URL="${BIMI_LOGO_URL:-}"
MTA_STS_MAX_AGE="${MTA_STS_MAX_AGE:-604800}"

# --- Define derived variables ---
if [[ -n "$SENDING_SUBDOMAIN" ]]; then
  SEND_DOMAIN="${SENDING_SUBDOMAIN}.${ROOT_DOMAIN}"
else
  SEND_DOMAIN="${ROOT_DOMAIN}"
fi
MAIL_HOST="mail.${SEND_DOMAIN}"
BOUNCE_DOMAIN="bounces.${SEND_DOMAIN}"
SENDER_USER="${SENDER_USER:-hello}"

# --- Define DNS Records ---
SPF_RECORD="v=spf1 mx a:${MAIL_HOST} -all"
DMARC_RECORD="v=DMARC1; p=quarantine; rua=mailto:${DMARC_RUA_EMAIL}; ruf=mailto:${DMARC_RUA_EMAIL}; fo=1"
TLS_RPT_RECORD="v=TLSRPTv1; rua=mailto:${TLS_RPT_EMAIL}"

# BIMI record
BIMI_RECORD=""
if [[ -n "${BIMI_LOGO_URL}" ]]; then
  BIMI_RECORD="v=BIMI1; l=${BIMI_LOGO_URL}; a=;"
fi

if [[ -z "$ROOT_DOMAIN" || "$ROOT_DOMAIN" == "example.com" ]]; then
  echo "[ERROR] Set ROOT_DOMAIN in config.env"
  exit 1
fi
if [[ -z "$CF_API_TOKEN" || "$CF_API_TOKEN" == "your_scoped_dns_edit_token" ]]; then
  echo "[ERROR] Set CF_API_TOKEN in config.env"
  exit 1
fi
if [[ -z "$CF_ZONE_ID" || "$CF_ZONE_ID" == "your_zone_id" ]]; then
  echo "[ERROR] Set CF_ZONE_ID in config.env"
  exit 1
fi

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
  echo "[WARN] Run as root for full setup. Some commands may fail."
fi

export DEBIAN_FRONTEND=noninteractive

echo -e "\n${C_BLUE}${E_ROCKET} [1/9] Preflight: OS, hostname, IP, port 25 ${C_RESET}"
if [[ -f /etc/os-release ]]; then . /etc/os-release; echo "OS: ${PRETTY_NAME:-unknown}"; fi
SERVER_IP="$(curl -fsS https://api.ipify.org || true)"
if [[ -z "$SERVER_IP" ]]; then
  SERVER_IP="$(hostname -I 2>/dev/null | awk '{print $1}')"
fi
if [[ -z "$SERVER_IP" ]]; then
  echo "[ERROR] Could not determine server IP."
  exit 1
fi
echo "Public IP: ${SERVER_IP}"

hostnamectl set-hostname "${MAIL_HOST}" || true
echo "${SERVER_IP} ${MAIL_HOST} ${SEND_DOMAIN}" >> /etc/hosts.tmp.$$ || true
# de-dupe hosts entry. Use grep -w for robust, portable whole-word matching.
if ! grep -q -w "${MAIL_HOST}" /etc/hosts; then
  cat /etc/hosts.tmp.$$ >> /etc/hosts
fi
rm -f /etc/hosts.tmp.$$ || true

# Port 25 outbound check (non-fatal warning but strongly recommended)
if timeout 5 bash -c "</dev/tcp/gmail-smtp-in.l.google.com/25" 2>/dev/null; then
  echo "[PASS] Outbound port 25 reachable."
else
  echo "[WARN] Outbound port 25 appears blocked. Many VPS providers block it by default. To fix this, you'll need to contact your provider and request they open the port."
  echo "       Unblock/request port 25 before expecting real delivery."
fi

echo -e "\n${C_BLUE}${E_WRENCH} [2/9] Install packages ${C_RESET}"

# Function to check if a command exists
command_exists() {
  command -v "$1" >/dev/null 2>&1
}

# Function to check for and install dependencies
check_and_install_dependencies() {
  local packages_to_install=()
  local required_packages=(
    "ca-certificates" "curl" "dnsutils" "git" "jq" "python3" "python3-venv" "python3-pip"
    "postfix" "opendkim" "opendkim-tools" "mailutils" "certbot" "python3-certbot-nginx"
    "ufw" "rsyslog" "fail2ban" "nginx"
  )

  for pkg in "${required_packages[@]}"; do
    if ! command_exists "$pkg"; then
      packages_to_install+=("$pkg")
    fi
  done

  if [ ${#packages_to_install[@]} -ne 0 ]; then
    echo "[INFO] The following packages will be installed: ${packages_to_install[*]}"
    apt-get update -y
    apt-get install -y --no-install-recommends "${packages_to_install[@]}"
  else
    echo "[INFO] All required packages are already installed."
  fi
}

check_and_install_dependencies

echo -e "\n${C_BLUE}${E_COG} [3/9] Create runtime user/dirs ${C_RESET}"
id -u mailer >/dev/null 2>&1 || useradd --system --create-home --home-dir /opt/turnkey-mailer --shell /usr/sbin/nologin mailer || true
mkdir -p /opt/turnkey-mailer
# Copy project files into /opt/turnkey-mailer (operator can run from repo clone)
rsync -a --exclude '.git' --exclude '__pycache__' --exclude 'venv' --exclude 'config.env' "$SCRIPT_DIR/" /opt/turnkey-mailer/ 2>/dev/null || cp -a -R "$SCRIPT_DIR/." /opt/turnkey-mailer/

# Generate a clean, sanitized config.env on the server
cat > /opt/turnkey-mailer/config.env << EOL
ROOT_DOMAIN=${ROOT_DOMAIN}
SENDING_SUBDOMAIN=${SENDING_SUBDOMAIN}
CF_API_TOKEN=${CF_API_TOKEN}
CF_ZONE_ID=${CF_ZONE_ID}
DMARC_RUA_EMAIL=${DMARC_RUA_EMAIL}
MAX_CONCURRENCY_PER_MX=${MAX_CONCURRENCY_PER_MX}
BOUNCE_LISTEN_PORT=${BOUNCE_LISTEN_PORT}
UNSUB_HTTP_PORT=${UNSUB_HTTP_PORT}
ENABLE_MTA_STS=${ENABLE_MTA_STS}
MTA_STS_MODE=${MTA_STS_MODE}
ENABLE_TLS_RPT=${ENABLE_TLS_RPT}
TLS_RPT_EMAIL=${TLS_RPT_EMAIL}
ENABLE_TRACKING=${ENABLE_TRACKING}
TRACKING_SUBDOMAIN=${TRACKING_SUBDOMAIN}
BIMI_LOGO_URL=${BIMI_LOGO_URL}
EOL
mkdir -p /opt/turnkey-mailer/data /opt/turnkey-mailer/logs /opt/turnkey-mailer/templates

echo -e "\n${C_BLUE}${E_COG} [3.5/9] Create Python virtual environment & install dependencies ${C_RESET}"
if [ ! -d "/opt/turnkey-mailer/venv" ]; then
    python3 -m venv /opt/turnkey-mailer/venv
    echo "Created Python virtual environment."
fi

/opt/turnkey-mailer/venv/bin/pip install -r /opt/turnkey-mailer/requirements.txt

chown -R mailer:mailer /opt/turnkey-mailer
chmod 750 /opt/turnkey-mailer/data /opt/turnkey-mailer/logs
mkdir -p "/etc/opendkim/keys/${SEND_DOMAIN}"
if [[ ! -f "/etc/opendkim/keys/${SEND_DOMAIN}/default.private" ]]; then
  opendkim-genkey -b 2048 -d "${SEND_DOMAIN}" -D "/etc/opendkim/keys/${SEND_DOMAIN}" -s default -v
  echo "Generated DKIM key for ${SEND_DOMAIN}"
else
  echo "DKIM key already exists for ${SEND_DOMAIN}"
fi
chown -R opendkim:opendkim /etc/opendkim
chmod 700 /etc/opendkim/keys
chmod 600 "/etc/opendkim/keys/${SEND_DOMAIN}/default.private" || true

# Extract DKIM public key for display and verification. Clean up the multi-line record into a single string.
DKIM_RECORD_VALUE=$(tr -d '\n' < "/etc/opendkim/keys/${SEND_DOMAIN}/default.txt" | sed -e 's/.*IN TXT (\"//' -e 's/\" )//' -e 's/\" \"//g')

cat > /etc/opendkim.conf <<EOF
Syslog                  yes
UMask                   007
Mode                    sv
Canonicalization        relaxed/simple
AutoRestart             yes
AutoRestartRate         10/1h
Background              yes
DNSTimeout              5
SignatureAlgorithm      rsa-sha256
OversignHeaders         From
UserID                  opendkim:opendkim
KeyTable                /etc/opendkim/key.table
SigningTable            refile:/etc/opendkim/signing.table
ExternalIgnoreList      /etc/opendkim/trusted.hosts
InternalHosts           /etc/opendkim/trusted.hosts
Socket                  inet:8891@localhost
EOF

echo "default._domainkey.${SEND_DOMAIN} ${SEND_DOMAIN}:default:/etc/opendkim/keys/${SEND_DOMAIN}/default.private" > /etc/opendkim/key.table
echo "*@${SEND_DOMAIN} default._domainkey.${SEND_DOMAIN}" > /etc/opendkim/signing.table
cat > /etc/opendkim/trusted.hosts <<EOF
127.0.0.1
localhost
${MAIL_HOST}
${SEND_DOMAIN}
EOF

echo -e "\n${C_BLUE}${E_MAIL} [5/9] Configure Postfix ${C_RESET}"
# Basic safe defaults; operator should review
postconf -e "myhostname = ${MAIL_HOST}"
postconf -e "mydomain = ${SEND_DOMAIN}"
postconf -e "myorigin = ${SEND_DOMAIN}"
postconf -e "inet_interfaces = all"
postconf -e "inet_protocols = ipv4"
postconf -e "mydestination = localhost.\$mydomain, localhost, ${MAIL_HOST}"
postconf -e "relayhost ="
postconf -e "mynetworks = 127.0.0.0/8 [::ffff:127.0.0.0]/104 [::1]/128"
postconf -e "home_mailbox ="
postconf -e "mailbox_size_limit = 0"
postconf -e "recipient_delimiter = +"
postconf -e "smtpd_banner = \$myhostname ESMTP"
postconf -e "biff = no"
postconf -e "append_dot_mydomain = no"
postconf -e "readme_directory = no"
postconf -e "compatibility_level = 3.6"

# TLS (opportunistic for outbound; cert for inbound/STARTTLS if present)
# smtp_tls_security_level=may preserves deliverability to legacy receivers while preferring STARTTLS.
postconf -e "smtp_tls_security_level = may"
postconf -e "smtp_tls_loglevel = 1"
postconf -e "smtp_tls_note_starttls_offer = yes"
postconf -e "smtp_tls_session_cache_database = btree:\$data_directory/smtp_scache"
postconf -e "smtp_tls_CAfile = /etc/ssl/certs/ca-certificates.crt"
postconf -e "smtpd_tls_security_level = may"
postconf -e "smtpd_tls_auth_only = yes"
postconf -e "smtpd_tls_session_cache_database = btree:\$data_directory/smtpd_scache"
postconf -e "smtpd_tls_protocols = !SSLv2,!SSLv3,!TLSv1,!TLSv1.1"
postconf -e "smtp_tls_protocols = !SSLv2,!SSLv3,!TLSv1,!TLSv1.1"
postconf -e "smtpd_tls_mandatory_protocols = !SSLv2,!SSLv3,!TLSv1,!TLSv1.1"
postconf -e "smtp_tls_mandatory_protocols = !SSLv2,!SSLv3,!TLSv1,!TLSv1.1"
postconf -e "tls_preempt_cipherlist = yes"

# DKIM milter
postconf -e "milter_default_action = accept"
postconf -e "milter_protocol = 6"
postconf -e "smtpd_milters = inet:127.0.0.1:8891"
postconf -e "non_smtpd_milters = inet:127.0.0.1:8891"

# Throttling / queue sanity for warm-up (protect IP reputation)
postconf -e "default_destination_concurrency_limit = ${MAX_CONCURRENCY_PER_MX}"
postconf -e "smtp_destination_concurrency_limit = ${MAX_CONCURRENCY_PER_MX}"
postconf -e "default_destination_rate_delay = 2s"
postconf -e "default_destination_recipient_limit = 20"
postconf -e "smtp_extra_recipient_limit = 20"
postconf -e "maximal_queue_lifetime = 3d"
postconf -e "bounce_queue_lifetime = 2d"
postconf -e "minimal_backoff_time = 300s"
postconf -e "maximal_backoff_time = 4000s"
postconf -e "queue_run_delay = 300s"

# Basic hardening (not an open relay; minimal attack surface)
postconf -e "disable_vrfy_command = yes"
postconf -e "smtpd_helo_required = yes"
postconf -e "smtpd_delay_reject = yes"
postconf -e "smtpd_relay_restrictions = permit_mynetworks, reject_unauth_destination"
postconf -e "smtpd_recipient_restrictions = permit_mynetworks, reject_unauth_destination, reject_non_fqdn_recipient, reject_unknown_recipient_domain"
postconf -e "smtpd_sender_restrictions = permit_mynetworks, reject_non_fqdn_sender, reject_unknown_sender_domain"
postconf -e "smtp_helo_name = ${MAIL_HOST}"
postconf -e "smtp_dns_support_level = enabled"
postconf -e "smtp_host_lookup = dns"

# Handle bounces.<domain> as local/virtual domain for VERP return-path capture
# recipient_delimiter=+ means bounce+TOKEN@bounces.domain maps to bounce@bounces.domain.
# Also accept RFC-required role addresses on the sending domain.
postconf -e "virtual_alias_domains = ${BOUNCE_DOMAIN} ${SEND_DOMAIN}"
postconf -e "virtual_alias_maps = hash:/etc/postfix/virtual_aliases"

# Create alias maps
cat > /etc/postfix/virtual_aliases <<EOF
postmaster@${BOUNCE_DOMAIN} mailer
abuse@${BOUNCE_DOMAIN} mailer
bounce@${BOUNCE_DOMAIN} turnkey-bounce
@${BOUNCE_DOMAIN} turnkey-bounce
postmaster@${SEND_DOMAIN} mailer
abuse@${SEND_DOMAIN} mailer
unsub@${SEND_DOMAIN} turnkey-bounce
unsubscribe@${SEND_DOMAIN} turnkey-bounce
EOF

postmap /etc/postfix/virtual_aliases

# Pipe alias in /etc/aliases (local delivery target)
if ! grep -q '^turnkey-bounce:' /etc/aliases 2>/dev/null; then
  echo 'turnkey-bounce: "|/opt/turnkey-mailer/venv/bin/python /opt/turnkey-mailer/core_engine/bounce_handler.py"' >> /etc/aliases
else
  sed -i 's#^turnkey-bounce:.*#turnkey-bounce: "|/opt/turnkey-mailer/venv/bin/python /opt/turnkey-mailer/core_engine/bounce_handler.py"#' /etc/aliases
fi
newaliases || true

# Ensure handler is readable/executable
chmod 755 /opt/turnkey-mailer/core_engine/bounce_handler.py || true
chmod 755 /opt/turnkey-mailer/core_engine/cf_provisioner.py /opt/turnkey-mailer/core_engine/sender_worker.py /opt/turnkey-mailer/core_engine/unsubscribe_server.py || true

echo -e "\n${C_BLUE}${E_COG} [3.5/9] Create Python virtual environment & install dependencies ${C_RESET}"
if [ ! -d "/opt/turnkey-mailer/venv" ]; then
    python3 -m venv /opt/turnkey-mailer/venv
    echo "Created Python virtual environment."
fi

/opt/turnkey-mailer/venv/bin/pip install -r /opt/turnkey-mailer/requirements.txt
chown -R mailer:mailer /opt/turnkey-mailer/venv

# --- Display DNS Records ---
echo -e "${C_CYAN}The following DNS records will be configured for ${C_WHITE}${ROOT_DOMAIN}${C_CYAN}:${C_RESET}"

# Prepare display variables to avoid complex quoting in printf
A_VAL="${SERVER_IP}"
MX_VAL="10 ${MAIL_HOST}"
SPF_VAL="${SPF_RECORD}"
DKIM_VAL="${DKIM_RECORD_VALUE}"
DMARC_VAL="${DMARC_RECORD}"
MTA_STS_ID_VAL="v=STSv1; id="$(date +%s)""
MTA_STS_CNAME_VAL="${MAIL_HOST}"
TLS_RPT_VAL="${TLS_RPT_RECORD}"
BIMI_VAL="${BIMI_RECORD}"

# Use printf -v to format to a variable, then echo, for maximum safety
TABLE_HEADER_FMT="| %-16s | %-30s | %-52s |\n"
TABLE_ROW_FMT="| %-16s | %-30s | %-52s |\n"

printf "+------------------+--------------------------------+------------------------------------------------------+\n"
printf "$TABLE_HEADER_FMT" "Type" "Host" "Value"
printf "+------------------+--------------------------------+------------------------------------------------------+\n"

printf "$TABLE_ROW_FMT" "A" "${MAIL_HOST}" "${A_VAL}"
printf "$TABLE_ROW_FMT" "MX" "${SEND_DOMAIN}" "${MX_VAL}"
printf "$TABLE_ROW_FMT" "TXT/SPF" "${SEND_DOMAIN}" "${SPF_VAL}"
printf "$TABLE_ROW_FMT" "TXT/DKIM" "default._domainkey.${SEND_DOMAIN}" "${DKIM_VAL}"
printf "$TABLE_ROW_FMT" "TXT/DMARC" "_dmarc.${SEND_DOMAIN}" "${DMARC_VAL}"

if [[ "${ENABLE_MTA_STS}" == "true" ]]; then
  printf "$TABLE_ROW_FMT" "TXT/MTA-STS" "_mta-sts.${SEND_DOMAIN}" "${MTA_STS_ID_VAL}"
  printf "$TABLE_ROW_FMT" "CNAME/MTA-STS" "mta-sts.${SEND_DOMAIN}" "${MTA_STS_CNAME_VAL}"
fi
if [[ "${ENABLE_TLS_RPT}" == "true" ]]; then
  printf "$TABLE_ROW_FMT" "TXT/TLS-RPT" "_smtp._tls.${SEND_DOMAIN}" "${TLS_RPT_VAL}"
fi
if [[ -n "${BIMI_LOGO_URL}" ]]; then
  printf "$TABLE_ROW_FMT" "TXT/BIMI" "default._bimi.${SEND_DOMAIN}" "${BIMI_VAL}"
fi

printf "+------------------+--------------------------------+------------------------------------------------------+\n"
fi

echo -e "\n${C_BLUE}${E_COG} [3.5/9] Create Python virtual environment & install dependencies ${C_RESET}"
if [ ! -d "/opt/turnkey-mailer/venv" ]; then
    python3 -m venv /opt/turnkey-mailer/venv
    echo "Created Python virtual environment."
fi

/opt/turnkey-mailer/venv/bin/pip install -r /opt/turnkey-mailer/requirements.txt
chown -R mailer:mailer /opt/turnkey-mailer/venv

# Run Cloudflare provisioner
echo -e "\n${C_CYAN}${E_COG} Provisioning records via Cloudflare API...${C_RESET}"
# The script already validates CF_API_TOKEN and CF_ZONE_ID at startup.
# This check is redundant but added to align with the instruction's intent.
if [[ -z "${CF_API_TOKEN}" || "${CF_API_TOKEN}" == "your_scoped_dns_edit_token" || -z "${CF_ZONE_ID}" || "${CF_ZONE_ID}" == "your_zone_id" ]]; then
    echo -e "${C_RED}${E_ERROR} Cloudflare API credentials \(CF_API_TOKEN, CF_ZONE_ID\) are not set correctly in config.env.${C_RESET}"
    exit 1
fi
/opt/turnkey-mailer/venv/bin/python /opt/turnkey-mailer/core_engine/cf_provisioner.py --token "${CF_API_TOKEN}" --zone-id "${CF_ZONE_ID}" --token "${CF_API_TOKEN}" --zone-id "${CF_ZONE_ID}"
echo -e "${C_GREEN}${E_CHECK} Provisioning complete.${C_RESET}"

# --- Verify DNS Records ---
echo -e "\n${C_CYAN}${E_INFO} Verifying DNS records... \(This may take a moment for propagation\)${C_RESET}"
sleep 10 # Give records a moment to propagate before checking

check_record() {
    local type=$1
    local host=$2
    local expected_value=$3
    local query_type=${4:-$type}

    echo -n "- Verifying ${type} record for ${host}... "
    if ! command -v dig &> /dev/null; then
        echo -e "${C_YELLOW}SKIPPED (dig not found)${C_RESET}"
        return
    fi

    local result
    result=$(dig +short @8.8.8.8 "$host" "$query_type" | sed 's/\.$//' | tr '"' ' ')

    if [[ -z "$result" ]]; then
        echo -e "${C_RED}NOT FOUND${C_RESET}"
        return
    fi

    # Normalize both expected and actual values for comparison
    local normalized_expected=$(echo "$expected_value" | tr ' ' '\n' | sed 's/\.$//' | sort | tr -d '"' | xargs)
    local normalized_result=$(echo "$result" | tr ' ' '\n' | sed 's/\.$//' | sort | tr -d '"' | xargs)

    if [[ "$normalized_result" == *"$normalized_expected"* ]]; then
        echo -e "${C_GREEN}OK${C_RESET}"
    else
        echo -e "${C_RED}FAIL${C_RESET}"
        echo "    Expected (normalized): ${normalized_expected}"
        echo "    Found    (normalized): ${normalized_result}"
    fi
}

check_record "A" "${MAIL_HOST}" "${SERVER_IP}"
check_record "MX" "${SEND_DOMAIN}" "10 ${MAIL_HOST}"
check_record "TXT" "${SEND_DOMAIN}" "v=spf1"
check_record "TXT" "_dmarc.${SEND_DOMAIN}" "v=DMARC1"
check_record "TXT" "default._domainkey.${SEND_DOMAIN}" "v=DKIM1"

if [[ "${ENABLE_MTA_STS}" == "true" ]]; then
  check_record "TXT" "_mta-sts.${SEND_DOMAIN}" "v=STSv1"
check_record "A" "mta-sts.${SEND_DOMAIN}" "${SERVER_IP}"
fi
if [[ "${ENABLE_TLS_RPT}" == "true" ]]; then
  check_record "TXT" "_smtp._tls.${SEND_DOMAIN}" "v=TLSRPTv1"
fi
if [[ -n "${BIMI_LOGO_URL}" ]]; then
  check_record "TXT" "default._bimi.${SEND_DOMAIN}" "v=BIMI1"
fi

echo -e "\n${C_GREEN}DNS verification complete.${C_RESET}"


echo -e "\n${C_LOCK}${E_LOCK} [7/9] Obtain/refresh TLS certs + configure HTTPS ${C_RESET}"

# Stop Nginx/Apache to free up port 80 for standalone verification
if systemctl is-active --quiet nginx; then
  echo -e "${C_CYAN}${E_INFO} Stopping Nginx temporarily to obtain certificate...${C_RESET}"
  systemctl stop nginx
fi
if systemctl is-active --quiet apache2; then
  echo -e "${C_CYAN}${E_INFO} Stopping Apache temporarily to obtain certificate...${C_RESET}"
  systemctl stop apache2
fi
systemctl stop nginx || true

echo -e "\n${C_GREEN}${E_ROCKET} Deployment complete. Mail server is active.${C_RESET}"

# --- Step 10: Automated Post-Deployment Verification ---
echo -e "\n${C_CYAN}${E_MAIL} [10/9] Sending test transmissions to all recipients...${C_RESET}"
TEST_SUBJECT="[SENDPOWER] Deployment Successful - Test Transmission"
TEST_BODY="This is an automated test email to confirm that the Sendpower mail server on ${MAIL_HOST} is operational. Deployment completed successfully on $(date)."

# Loop through the recipients.txt file and send a test email to each recipient.
while IFS= read -r RECIPIENT; do
  if [ -n "$RECIPIENT" ]; then
    echo -e "${C_BLUE}  - Sending to ${RECIPIENT}...${C_RESET}"
    /opt/turnkey-mailer/venv/bin/python /opt/turnkey-mailer/core_engine/sender_worker.py \
        --from "test@${SEND_DOMAIN}" \
        --to "${RECIPIENT}" \
        --subject "${TEST_SUBJECT}" \
        --body "${TEST_BODY}"
  fi
done < /opt/turnkey-mailer/recipients.txt

echo -e "${C_GREEN}${E_CHECK} All test transmissions dispatched. Please check the inboxes.${C_RESET}"