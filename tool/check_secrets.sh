#!/usr/bin/env bash
set -euo pipefail

echo "Checking for committed secret files..."
if find . -type f \( -name 'passwords.yaml' -o -name '*.jks' -o -name '*.key' -o -name '.env' \) | grep -q .; then
  echo "ERROR: Forbidden secret file found in repository!"
  exit 1
fi

echo "Scanning Flutter lib/ for exposed API keys or Gnani headers..."
if grep -rnE '(AIza[0-9A-Za-z_-]{20,}|X-API-Key-ID|api\.vachana\.ai|gnaniApiKey)' mess_meter_flutter/lib/; then
  echo "ERROR: Secret or server-only Gnani endpoint leaked into Flutter lib/!"
  exit 1
fi

echo "Secret check passed cleanly."
