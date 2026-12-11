#!/bin/bash
# Usage: ./utils/generate_dkim.sh yourdomain.com

if [ -z "$1" ]; then
  echo "Usage: $0 yourdomain.com"
  exit 1
fi

DOMAIN=$1
SELECTOR="default"
KEY_DIR="dkim_keys"

mkdir -p $KEY_DIR

openssl genrsa -out "$KEY_DIR/$DOMAIN.private" 2048
openssl rsa -in "$KEY_DIR/$DOMAIN.private" -pubout -outform PEM -out "$KEY_DIR/$DOMAIN.public"

PUBLIC_KEY=$(grep -v -- '-----' "$KEY_DIR/$DOMAIN.public" | tr -d '\n')

DNS_RECORD="$SELECTOR._domainkey IN TXT \"v=DKIM1; k=rsa; p=$PUBLIC_KEY\""

echo "--------------------------------------------------"
echo "DKIM Private Key saved to: $KEY_DIR/$DOMAIN.private"
echo "Add the following TXT record to your DNS for $DOMAIN:"
echo "--------------------------------------------------"
echo ""
echo "$DNS_RECORD" > "$KEY_DIR/$DOMAIN.txt"
cat "$KEY_DIR/$DOMAIN.txt"

echo ""
echo "--------------------------------------------------"