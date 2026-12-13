#!/bin/bash
# SendPower - Test Email Sender

# --- Color and Emoji Definitions ---
C_BLUE="\033[1;34m"
C_GREEN="\033[1;32m"
C_RED="\033[1;31m"
C_YELLOW="\033[1;33m"
C_CYAN="\033[1;36m"
C_RESET="\033[0m"

E_ROCKET="🚀"
E_CHECK="✅"
E_WARN="⚠️"
E_ERROR="❌"
E_INFO="ℹ️"
E_COG="⚙️"

set -e # Exit on any error

# --- Activate Virtual Environment ---
echo -e "${C_CYAN}${E_COG} Activating virtual environment...${C_RESET}"
if [ -f "/opt/turnkey-mailer/venv/bin/activate" ]; then
    source "/opt/turnkey-mailer/venv/bin/activate"
    echo -e "${C_GREEN}${E_CHECK} Virtual environment activated.${C_RESET}"
else
    echo -e "${C_YELLOW}${E_WARN} Virtual environment not found at /opt/turnkey-mailer/venv. Running with system Python.${C_RESET}"
fi

# --- Check for Python --- 
if ! command -v python3 &> /dev/null
then
    echo -e "${C_RED}${E_ERROR} python3 could not be found. Please install Python 3.${C_RESET}"
    exit 1
fi

# --- Find Email Body ---
echo -e "${C_CYAN}${E_INFO} Looking for email body file...${C_RESET}"
if [ -f "body.html" ]; then
    BODY_FILE="body.html"
    echo -e "${C_GREEN}${E_CHECK} Found body.html.${C_RESET}"
elif [ -f "body.txt" ]; then
    BODY_FILE="body.txt"
    echo -e "${C_GREEN}${E_CHECK} Found body.txt.${C_RESET}"
else
    echo -e "${C_RED}${E_ERROR} Neither body.html nor body.txt found in the current directory.${C_RESET}"
    exit 1
fi

# --- Run the Test Sender ---
echo -e "\n${C_BLUE}${E_ROCKET} Sending test email...${C_RESET}"
python3 /opt/turnkey-mailer/engine/control_plane.py --config "/opt/turnkey-mailer/config.env" --recipients "$TEST_EMAIL_RECIPIENTS" --subject "Test Email from SendPower" --body "$BODY_FILE" --sender "$SENDER_EMAIL" --name "$SENDER_NAME" $DRY_RUN_FLAG

echo -e "\n${C_GREEN}${E_CHECK} Test script finished.${C_RESET}"