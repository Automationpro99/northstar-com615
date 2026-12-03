#!/usr/bin/env bash
# E2 on Cisco's always-on Catalyst 9000v sandbox (CFG-01 to CFG-03, SEC-01):
#   NETCONF capabilities + the device's own YANG model, RESTCONF read -> change -> verify -> rollback,
#   NETCONF edit, negative tests, CLI cross-checks over SSH, and a multi-device read.
# Asks for the sandbox credentials; nothing is stored on disk. Shared device: only touches one free loopback.
# Usage, from programmability/ with the venv active:   bash e2_run.sh
set -uo pipefail
cd "$(dirname "$0")"
EV=../evidence
read -rp "Sandbox host [devnetsandboxiosxec9k.cisco.com]: " IOSXE_HOST
IOSXE_HOST=${IOSXE_HOST:-devnetsandboxiosxec9k.cisco.com}
read -rp "Sandbox username (from Access Details): " IOSXE_USER
read -rsp "Sandbox password (nothing shows as you type): " IOSXE_PASS; echo
export IOSXE_HOST IOSXE_USER IOSXE_PASS

# SSH for the CLI cross-checks reuses the same password through a throwaway askpass helper (no secret on disk).
ASK=$(mktemp /tmp/e2askpass.XXXXXX)
cat > "$ASK" <<'EOF'
#!/bin/sh
printf '%s\n' "$IOSXE_PASS"
EOF
chmod 700 "$ASK"; trap 'rm -f "$ASK"' EXIT
cli() { SSH_ASKPASS="$ASK" SSH_ASKPASS_REQUIRE=force DISPLAY=:0 ssh -o StrictHostKeyChecking=accept-new \
        -o ConnectTimeout=20 "$IOSXE_USER@$IOSXE_HOST" "$1" 2>&1 | tr -d '\r'; }
stamp() { echo "--- $(date '+%Y-%m-%d %H:%M:%S') $*"; }

echo "Finding a free loopback number (shared device, so we never touch anyone else's)..."
LOOP_ID=$(python - <<'EOF'
import os, requests
requests.packages.urllib3.disable_warnings()
h, a = os.environ["IOSXE_HOST"], (os.environ["IOSXE_USER"], os.environ["IOSXE_PASS"])
for n in range(177, 200):
    r = requests.get(f"https://{h}/restconf/data/ietf-interfaces:interfaces/interface=Loopback{n}",
                     auth=a, headers={"Accept": "application/yang-data+json"}, verify=False, timeout=30)
    if r.status_code == 401: print("AUTH"); break
    if r.status_code == 404: print(n); break
EOF
)
case "$LOOP_ID" in
  AUTH) echo "The sandbox refused the username/password (401). Check Access Details and run again."; exit 1;;
  ''|*[!0-9]*) echo "Could not reach RESTCONF on $IOSXE_HOST. Is the sandbox launched?"; exit 1;;
esac
export LOOP_ID; echo "Using Loopback$LOOP_ID"

{ stamp "E2-01 CLI baseline"; cli "show version | include Cisco IOS XE Software"; cli "show ip interface brief"; } | tee "$EV/E2-01_cli-baseline.txt"
{ stamp "E2-02 NETCONF capabilities + YANG model from the device"; python netconf_read.py caps
  echo; echo "pyang tree of ietf-interfaces (as implemented by this device):"; pyang -f tree -p . ietf-interfaces.yang 2>&1 | head -40; } | tee "$EV/E2-02_caps.txt"
{ stamp "E2-03 RESTCONF GET"; python restconf_change.py read; } | tee "$EV/E2-03_get.txt"
{ stamp "E2-04 RESTCONF PUT twice (expect 201 then 204)"; python restconf_change.py put; } | tee "$EV/E2-04_put.txt"
{ stamp "E2-05 CLI after PUT"; cli "show running-config interface Loopback$LOOP_ID"; } | tee "$EV/E2-05_cli-after-put.txt"
{ stamp "E2-06 NETCONF edit-config"; python netconf_read.py edit
  stamp "CLI after NETCONF edit"; cli "show running-config interface Loopback$LOOP_ID"; } | tee "$EV/E2-06_netconf-edit.txt"
{ stamp "E2-07 negative tests (expect 401, 400, 404)"; python restconf_change.py bad
  stamp "CLI after negative tests (loopback unchanged)"; cli "show running-config interface Loopback$LOOP_ID"; } | tee "$EV/E2-07_negative.txt"
{ stamp "E2-08 rollback: DELETE then GET (expect 204 then 404)"; python restconf_change.py delete
  stamp "CLI after rollback"; cli "show ip interface brief | include Loopback$LOOP_ID"; echo "(no line above = Loopback$LOOP_ID is gone)"; } | tee "$EV/E2-08_rollback.txt"
{ stamp "E2-09 multi-device read: the sandbox plus an unreachable test address (192.0.2.10, RFC 5737)"
  IOSXE_HOSTS="$IOSXE_HOST,192.0.2.10" python multi_read.py; } | tee "$EV/E2-09_multi-read.txt"
cp inventory.csv "$EV/E2-09_inventory.csv" 2>/dev/null
echo; echo "E2 done with Loopback$LOOP_ID. Evidence files: $EV/E2-0*"
