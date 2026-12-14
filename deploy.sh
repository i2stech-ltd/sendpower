#!/bin/bash

# Sendpower - Turnkey Mail Server Deployment Script

# --- Configuration & Argument Handling ---
# This script supports two modes of configuration:
# 1. CI/CD (Automated): Pass ROOT_DOMAIN, CF_API_TOKEN, and CF_ZONE_ID as arguments.
#    ./deploy.sh "example.com" "api-token" "zone-id"
# 2. Manual Execution: Create a `config.env` file in the same directory and populate the values there.
#
# Arguments will ALWAYS override values from config.env.

# Exit immediately if a command exits with a non-zero status.
set -e
# Print every command being executed to the terminal for debugging.
set -x

# Trap errors and print a message before exiting.
trap 'echo "[ERROR] An error occurred on line $LINENO. Aborting deployment." >&2' ERR

# --- Force script to run from its own directory ---
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# --- Clean Slate ---
echo "[INFO] Ensuring a clean deployment environment..."
rm -rf /opt/turnkey-mailer

# --- Configuration Loading ---

# 1. Load from config.env if it exists
if [ -f "config.env" ]; then
    echo "[INFO] Loading configuration from config.env file."
    set -a
    source "config.env"
    set +a
fi

# 2. Override with command-line arguments if they are provided
if [ -n "$1" ]; then
    echo "[INFO] Overriding ROOT_DOMAIN with provided argument."
    ROOT_DOMAIN=$1
fi
if [ -n "$2" ]; then
    echo "[INFO] Overriding CF_API_TOKEN with provided argument."
    CF_API_TOKEN=$2
fi
if [ -n "$3" ]; then
    echo "[INFO] Overriding CF_ZONE_ID with provided argument."
    CF_ZONE_ID=$3
fi

# 3. Create default config.env if it doesn't exist (for manual setup)
if [[ ! -f ./config.env && -z "$ROOT_DOMAIN" ]]; then
  echo "[INFO] config.env not found and no arguments provided. A default config.env will be created."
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
DMARC_RUA_EMAIL="postmaster@example.com"
EOL
  exit 1
fi

# 4. Validate the final configuration
if [[ -z "$ROOT_DOMAIN" || "$ROOT_DOMAIN" == "example.com" ]]; then
  echo "[ERROR] ROOT_DOMAIN is not set. Please provide it as an argument or set it in config.env."
  exit 1
fi
if [[ -z "$CF_API_TOKEN" || "$CF_API_TOKEN" == "your_scoped_dns_edit_token" ]]; then
  echo "[ERROR] CF_API_TOKEN is not set. Please provide it as an argument or set it in config.env."
  exit 1
fi
if [[ -z "$CF_ZONE_ID" || "$CF_ZONE_ID" == "your_zone_id" ]]; then
  echo "[ERROR] CF_ZONE_ID is not set. Please provide it as an argument or set it in config.env."
  exit 1
fi

echo "[SUCCESS] Configuration validated."

# --- Apply Defaults & Define Derived Variables ---
# Apply defaults for any variables that might not have been in config.env
SENDING_SUBDOMAIN="${SENDING_SUBDOMAIN:-m1}"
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

# Define derived variables
if [[ -n "$SENDING_SUBDOMAIN" ]]; then
  SEND_DOMAIN="${SENDING_SUBDOMAIN}.${ROOT_DOMAIN}"
else
  SEND_DOMAIN="${ROOT_DOMAIN}"
fi
MAIL_HOST="mail.${SEND_DOMAIN}"
BOUNCE_DOMAIN="bounces.${SEND_DOMAIN}"
SENDER_USER="hello"

# --- Define DNS Records ---
SPF_RECORD="v=spf1 mx a:${MAIL_HOST} -all"
DMARC_RECORD="v=DMARC1; p=quarantine; rua=mailto:${DMARC_RUA_EMAIL}; ruf=mailto:${DMARC_RUA_EMAIL}; fo=1"
TLS_RPT_RECORD="v=TLSRPTv1; rua=mailto:${TLS_RPT_EMAIL}"

# BIMI record
BIMI_RECORD=""
if [[ -n "${BIMI_LOGO_URL}" ]]; then
  BIMI_RECORD="v=BIMI1; l=${BIMI_LOGO_URL}; a=;"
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
check_and_install_dependencies

echo -e "\n${C_BLUE}${E_COG} [2.5/9] Configure and start SpamAssassin ${C_RESET}"
# Enable the spamd service to run at boot
systemctl enable spamd
# Start the spamd service immediately
systemctl start spamd
# Add a small delay to allow the service to start
sleep 2
# Check the status to be sure
echo "[INFO] Checking SpamAssassin service status..."
systemctl status spamd --no-pager || true
# Display the latest logs from spamd
echo "[INFO] Displaying latest SpamAssassin logs..."
journalctl -u spamd -n 50 --no-pager || true
# Restart spamd to apply any changes
echo "[INFO] Restarting SpamAssassin service..."
systemctl restart spamd
sleep 2
echo "[INFO] Final SpamAssassin service status check..."
systemctl status spamd --no-pager || true
# Optional: Check the status to be sure
systemctl status spamd --no-pager || true() {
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
mkdir -p "$SCRIPT_DIR/data" "$SCRIPT_DIR/logs" "$SCRIPT_DIR/templates"

echo -e "\n${C_BLUE}${E_COG} [3.5/9] Create Python virtual environment & install dependencies ${C_RESET}"
if [ ! -d "$SCRIPT_DIR/venv" ]; then
    python3 -m venv "$SCRIPT_DIR/venv"
    echo "Created Python virtual environment."
fi

"$SCRIPT_DIR/venv/bin/pip" install -r "$SCRIPT_DIR/requirements.txt"

chown -R mailer:mailer "$SCRIPT_DIR"
chmod 750 "$SCRIPT_DIR/data" "$SCRIPT_DIR/logs"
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
DKIM_RECORD_VALUE=$(awk -F'"' '{for (i=2; i<=NF; i+=2) printf "%s", $i}' "/etc/opendkim/keys/${SEND_DOMAIN}/default.txt" | sed 's/.*p=//')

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
  echo 'turnkey-bounce: "|/root/sendpower/venv/bin/python /root/sendpower/core_engine/bounce_handler.py"' >> /etc/aliases
else
  sed -i 's#^turnkey-bounce:.*#turnkey-bounce: "|/root/sendpower/venv/bin/python /root/sendpower/core_engine/bounce_handler.py"#' /etc/aliases
fi
newaliases || true

# Ensure handler is readable/executable
chmod 755 "$SCRIPT_DIR/core_engine/bounce_handler.py" || true
chmod 755 "$SCRIPT_DIR/core_engine/cf_provisioner.py" "$SCRIPT_DIR/core_engine/sender_worker.py" "$SCRIPT_DIR/core_engine/unsubscribe_server.py" || true

# --- Display DNS Records ---
echo -e "${C_CYAN}The following DNS records will be configured for ${C_WHITE}${ROOT_DOMAIN}${C_CYAN}:${C_RESET}"

# Prepare display variables to avoid complex quoting in printf
A_VAL="${SERVER_IP}"
MX_VAL="10 ${MAIL_HOST}"
SPF_VAL="${SPF_RECORD}"
DKIM_VAL="${DKIM_RECORD_VALUE}"
DMARC_VAL="${DMARC_RECORD}"
MTA_STS_ID_VAL="v=STSv1; id=$(date +%s)"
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

# Run Cloudflare provisioner
echo -e "\n${C_CYAN}${E_COG} Provisioning records via Cloudflare API...${C_RESET}"
"$SCRIPT_DIR/venv/bin/python" "$SCRIPT_DIR/core_engine/cf_provisioner.py" --token "${CF_API_TOKEN}" --zone-id "${CF_ZONE_ID}" --domain "${ROOT_DOMAIN}"
echo -e "${C_GREEN}${E_CHECK} Provisioning complete.${C_RESET}"

# --- Verify DNS Records ---
echo -e "\n${C_CYAN}${E_INFO} Verifying DNS records... \(This may take a moment for propagation\)${C_RESET}"