#!/bin/bash

# SendPower SOTA - Automated Smoke Test
# This script validates that the deployment was successful and all components are running.

set -e

PASSED_CHECKS=0
FAILED_CHECKS=0

# Helper function for printing test results
function check_result() {
  if [ $? -eq 0 ]; then
    echo -e "\e[32mPASS\e[0m"
    ((PASSED_CHECKS++))
  else
    echo -e "\e[31mFAIL\e[0m"
    ((FAILED_CHECKS++))
  fi
}

echo "[INFO] Starting SendPower Smoke Test..."

# --- Test 1: System Services ---
echo -n "[TEST] Checking KumoMTA service status... "
systemctl is-active --quiet kumomta
check_result

echo -n "[TEST] Checking SendPower service status... "
systemctl is-active --quiet sendpower.service
check_result

# --- Test 2: Network Listeners ---
echo -n "[TEST] Checking KumoMTA SMTP listener (port 2525)... "
ss -tlnp | grep ':2525' | grep -q 'kumo-server'
check_result

echo -n "[TEST] Checking SendPower API listener (port 8000)... "
ss -tlnp | grep ':8000' | grep -q 'uvicorn'
check_result

# --- Test 3: API & UI Health ---
echo -n "[TEST] Checking FastAPI backend health endpoint... "
curl -s --fail http://127.0.0.1:8000/ | grep -q 'SendPower Control Plane is running.'
check_result

echo -n "[TEST] Checking if frontend index.html is served... "
curl -s --fail http://127.0.0.1:8000/ | grep -q '<div id="root"></div>'
check_result

# --- Test 4: Core Email Pipeline ---
echo "[INFO] Performing end-to-end email injection test..."
TEST_EMAIL_RECIPIENT="test@example.com"
TEST_EMAIL_SENDER="smoke-test@$(hostname -f)"

# Use kumo-cli to inject a test email. This is the most reliable way to test the MTA directly.
/opt/kumomta/sbin/kumo-cli inject --recipient "$TEST_EMAIL_RECIPIENT" --sender "$TEST_EMAIL_SENDER" <<EOF
Subject: KumoMTA Smoke Test

This is a test email injected by the SendPower smoke test.
EOF

# Check the KumoMTA logs for evidence of the successful injection and processing.
# We give it a few seconds to process.
sleep 5
echo -n "[TEST] Verifying email processing in KumoMTA logs... "
journalctl -u kumomta --since "1 minute ago" | grep -q "Received message from 127.0.0.1"
check_result

# --- Final Report ---
echo "--------------------------------------------------"
echo "Smoke Test Complete."
echo "Passed Checks: $PASSED_CHECKS"
echo "Failed Checks: $FAILED_CHECKS"
echo "--------------------------------------------------"

if [ $FAILED_CHECKS -ne 0 ]; then
  echo -e "\e[31m[ERROR] One or more smoke tests failed. Please review the logs."
  exit 1
else
  echo -e "\e[32m[SUCCESS] All smoke tests passed. The SendPower platform is running correctly."
fi