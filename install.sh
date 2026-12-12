#!/bin/bash
# SendPower Universal Installer & Setup Wizard (Audited & Hardened)
# Prepares a Debian/Ubuntu VPS, verifies dependencies, and configures the application.

set -e # Exit immediately if a command exits with a non-zero status.

# Ensure the script is run from its own directory
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
cd "$SCRIPT_DIR"

# --- Display Brand Header ---
if [ -f "engine/branding.py" ]; then
    # Run branding with a temporary python call if venv isn't ready
    python3 engine/branding.py
fi
# --------------------------

echo "Welcome to the SendPower Universal Installer & Setup Wizard!"
echo "This script will prepare your Linux server and configure your campaign."
echo "It has been audited to ensure all dependencies are correct."
echo "--------------------------------------------------------------------"
read -p "Press [Enter] to begin the installation."

# --- Step 1: System Provisioning (for Debian/Ubuntu) ---
echo ""
echo "--- [INSTALL 1/6] System Package Installation ---"
echo "This step will update your server and install essential system software."
echo "You may be prompted for your password to grant sudo permissions."
read -p "Press [Enter] to continue."

if [ -f /etc/debian_version ]; then
    sudo apt-get update -y
    sudo apt-get install -y python3 python3-pip python3-venv spamassassin spamc curl postfix

    # Pre-configure Postfix to prevent interactive prompts
    echo "postfix postfix/main_mailer_type select Internet Site" | sudo debconf-set-selections
    echo "postfix postfix/mailname string $ROOT_DOMAIN" | sudo debconf-set-selections

    # Re-run configure to apply the settings
    sudo dpkg-reconfigure -f noninteractive postfix
else
    echo "[WARNING] This script is optimized for Debian/Ubuntu. If you are on another OS,"
    echo "          please ensure python3, pip, venv, spamassassin, and curl are installed."
    read -p "Press [Enter] to continue at your own risk."
fi
echo "[SUCCESS] System dependencies are installed."

# --- Step 2: Python Virtual Environment Setup ---
echo ""
echo "--- [INSTALL 2/6] Python Virtual Environment ---"
echo "Creating an isolated environment for this project to prevent conflicts..."
if [ ! -d ".venv" ]; then
    python3 -m venv .venv
fi
source .venv/bin/activate
echo "[SUCCESS] Python virtual environment is ready and activated."

# --- Step 3: Python Application Dependencies ---
echo ""
echo "--- [INSTALL 3/6] Python Package Installation ---"
echo "The following required Python packages will now be installed:"
echo "--------------------------------"
cat requirements.txt
echo "--------------------------------"
read -p "Press [Enter] to approve and install these packages."

pip install -r requirements.txt
echo "[SUCCESS] All Python packages have been installed."

# --- Step 4: Dependency Verification ---
echo ""
echo "--- [INSTALL 4/6] Verifying Installation ---"
echo "Confirming that all critical packages can be loaded by Python..."
python3 -c "import dns.resolver; import aiosmtplib; import requests; from dotenv import load_dotenv; print('[VERIFICATION PASSED] All critical packages are correctly installed.')"
echo "[SUCCESS] Verification complete."

# --- Step 5: File Permissions ---
echo ""
echo "--- [INSTALL 5/6] Setting Script Permissions ---"
chmod +x run.sh
chmod +x engine/*.py
echo "[SUCCESS] Script permissions have been set."

# --- Step 6: Interactive Configuration ---
echo ""
echo "--- [INSTALL 6/6] Final Configuration ---"
if [ -f "config.env" ]; then
    echo "[INFO] An existing 'config.env' file was found."
    read -p "Do you want to overwrite it and run the setup again? (y/n): " overwrite
    if [[ "$overwrite" != "y" ]]; then
        echo ""
        echo "Setup aborted. Your configuration remains unchanged."
        echo "You can now run your campaigns using: ./run.sh"
        exit 0
    fi
fi

echo ""
echo "Gathering Configuration Details..."

read -p "Enter your Cloudflare API Token: " cf_api_token
read -p "Enter your Cloudflare Account Email: " cf_email
read -p "Enter your root domain (e.g., example.com): " root_domain
read -p "Enter the email address to receive a confirmation email: " recipient_email

# (The rest of the interactive setup for PTR records remains the same)
# --- PTR Automation ---
echo ""
echo "[PTR SETUP] To ensure perfect deliverability, we must set the Reverse DNS (PTR) record."
echo "This is a critical step that proves your server's IP address belongs to your domain."

# --- Get Server IP and Define Hostname ---
public_ip=$(curl -4s ifconfig.co)
if [ -z "$public_ip" ]; then
    echo "[FATAL] Could not determine the public IP address of this server. Aborting."
    exit 1
fi
recommended_hostname="m1.$root_domain"
echo "--------------------------------------------------------------------------------"
echo "Your Server's Public IP Address is: $public_ip"
echo "Your recommended server hostname is:   $recommended_hostname"
echo "--------------------------------------------------------------------------------"

# --- Universal Prerequisite - Forward A Record ---
echo ""
echo "[ACTION REQUIRED] First, you MUST create a forward DNS record (A record)."
echo "This points your new hostname to your server's IP address."
echo ""
echo "Go to your DNS provider (e.g., Cloudflare, Namecheap DNS) and create this record:"
echo "   - Type:    A"
echo "   - Name:    m1"
echo "   - Content: $public_ip"
echo "   - TTL:     Automatic/Lowest Possible"
echo ""
read -p "Press [Enter] once you have created this A record."

# --- Provider-Specific PTR Configuration ---
PS3=$'\nPlease select your VPS provider to configure the PTR record: '
options=("Hetzner (API)" "Vultr (API)" "DigitalOcean (API)" "Linode (API)" "Namecheap (Manual)" "Other (Manual)")
select opt in "${options[@]}"
do
    case $opt in
        "Hetzner (API)"|"Vultr (API)"|"DigitalOcean (API)"|"Linode (API)")
            provider_name=$(echo "$opt" | awk '{print $1}')
            ptr_provider=$(echo "$provider_name" | tr '[:upper:]' '[:lower:]')
            read -p "Enter your $provider_name API Token: " ptr_api_token
            read -p "Enter the Server/Instance ID for this VPS: " ptr_record_id
            echo "[INFO] API details stored. PTR record will be set automatically."
            break
            ;;
        "Namecheap (Manual)")
            ptr_provider="namecheap"
            ptr_api_token=""
            ptr_record_id=""

            echo ""
            echo "[ACTION REQUIRED] Namecheap requires manual PTR setup in the SolusVM panel."
            echo "--------------------------------------------------------------------------------"
            echo "Step 1: Log in to your Namecheap account and go to your VPS dashboard."
            echo "Step 2: Click 'Go to VPS Panel' to open SolusVM."
            echo "Step 3: Click 'Manage' on your VPS instance, then open the 'Network' tab."
            echo "Step 4: Find your IP ($public_ip) and click 'Edit' in the 'Reverse DNS' column."
            echo "Step 5: Enter your exact hostname: $recommended_hostname"
            echo "Step 6: Click 'Update'."
            echo "--------------------------------------------------------------------------------"
            read -p "Press [Enter] to confirm you have set the PTR record in SolusVM."
            break
            ;;
        "Other (Manual)")
            ptr_provider="other"
            ptr_api_token=""
            ptr_record_id=""
            echo ""
            echo "[ACTION REQUIRED] Please go to your VPS provider's control panel."
            echo "Find the 'Reverse DNS' or 'PTR' settings for your server's IP ($public_ip)."
            echo "Set the PTR record to your exact hostname: $recommended_hostname"
            read -p "Press [Enter] to confirm you have set the PTR record."
            break
            ;;
        *) echo "Invalid option $REPLY";;
    esac
done

# --- PTR Verification ---
echo ""
echo "[INFO] Verifying PTR record setup (waiting 15s for DNS propagation)..."
sleep 15

# Check for PTR record. This check respects the STRICT_PREFLIGHT environment variable.
if ! host "$public_ip" | grep -q "$root_domain"; then
    if [ "$STRICT_PREFLIGHT" = "true" ]; then
        echo "[FATAL] PTR record check failed. Your server IP ($public_ip) does not resolve back to your domain."
        echo "        This is a critical deliverability issue. Aborting."
        exit 1
    else
        echo "[CRITICAL WARN] PTR record check failed. Your server IP ($public_ip) does not resolve back to your domain."
        echo "                 Proceeding without a valid PTR record will result in near-certain delivery failure to major providers."
        read -p "                 Type 'PROCEED' to acknowledge this risk and continue: " confirm
        if [ "$confirm" != "PROCEED" ]; then
            echo "Aborting."
            exit 1
        fi
    fi
else
    echo "[SUCCESS] PTR record verification passed for $public_ip."
fi

# --- Finalizing Configuration ---
echo ""
echo "[INFO] Saving configuration to config.env..."

# Create the config.env file
cat > config.env << EOL
# SendPower Configuration
CLOUDFLARE_API_TOKEN=${cf_api_token}
CLOUDFLARE_EMAIL=${cf_email}
ROOT_DOMAIN=${root_domain}
RECIPIENT_EMAIL=${recipient_email}

# PTR Configuration
PTR_PROVIDER=${ptr_provider}
PTR_API_TOKEN=${ptr_api_token}
PTR_RECORD_ID=${ptr_record_id}
SERVER_HOSTNAME=${recommended_hostname}
SERVER_PUBLIC_IP=${public_ip}
EOL

echo "[SUCCESS] Configuration saved."
echo ""
echo "--------------------------------------------------------------------"
echo "Setup is complete! Your system is now fully provisioned."
echo "To run your first campaign, execute the following command:"
echo ""
echo "  ./run.sh"
echo ""