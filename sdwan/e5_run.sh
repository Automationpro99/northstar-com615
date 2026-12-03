#!/usr/bin/env bash
# E5 (WAN-01, MON-06): read-only look at Cisco's shared, always-on Catalyst SD-WAN Manager.
# Logs in, lists every device with one timed API call, reads the OMP/BFD counters, logs out.
# Sends no POST except the login and never changes templates, policies or devices.
# The negative test uses a made-up username, so the shared account is not pushed towards a lockout.
# Usage, from the project root with the venv active:   bash sdwan/e5_run.sh   (or: bash sdwan/e5_run.sh negative)
set -uo pipefail
cd "$(dirname "$0")/.."
EV=evidence
stamp() { echo "--- $(date '+%Y-%m-%d %H:%M:%S') $*"; }
read -rp "SD-WAN Manager host [sandbox-sdwan-2.cisco.com]: " H
H=${H:-sandbox-sdwan-2.cisco.com}
if [ "${1:-}" = "negative" ]; then   # rerun only the refused-login test; no real password needed
  { stamp "E5-02 negative: unknown username (expect the login to be refused and nothing else sent)"
    SDWAN_URL="https://$H" SDWAN_USER=nel-wrong-user SDWAN_PASS=wrong-password python sdwan/sdwan_inventory.py; } 2>&1 | tee "$EV/E5-02_wrong-creds.txt"
  exit
fi
read -rp "Username [devnetuser]: " SDWAN_USER
SDWAN_USER=${SDWAN_USER:-devnetuser}
read -rsp "Password (nothing shows as you type): " SDWAN_PASS; echo
export SDWAN_URL="https://$H" SDWAN_USER SDWAN_PASS
{ stamp "E5-01 inventory from SD-WAN Manager (read-only)"; python sdwan/sdwan_inventory.py; } 2>&1 | tee "$EV/E5-01_inventory.txt"
{ stamp "E5-02 negative: unknown username (expect the login to be refused and nothing else sent)"
  SDWAN_USER=nel-wrong-user SDWAN_PASS=wrong-password python sdwan/sdwan_inventory.py; } 2>&1 | tee "$EV/E5-02_wrong-creds.txt"
echo; echo "E5 done. Evidence: $EV/E5-01_inventory.txt, E5-01_devices.json, E5-02_wrong-creds.txt"
