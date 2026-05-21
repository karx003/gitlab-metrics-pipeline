#!/bin/bash

# Fetch Bearer token from Azure AD using Service Principal
# Replace the placeholders below with your actual values
TOKEN=$(curl -s -X POST \
  "https://login.microsoftonline.com/<TENANT_ID>/oauth2/v2.0/token" \
  -d "client_id=<CLIENT_ID>" \
  -d "client_secret=<CLIENT_SECRET>" \
  -d "scope=https://monitor.azure.com/.default" \
  -d "grant_type=client_credentials" | python3 -c "import sys,json; print(json.load(sys.stdin)['access_token'])")

export AZURE_TOKEN="$TOKEN"
telegraf --config /etc/telegraf/telegraf.conf
