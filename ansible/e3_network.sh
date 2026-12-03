#!/usr/bin/env bash
# E3 network half (AUT-01 to AUT-03, OPS-01) on Cisco's shared Catalyst 9000v sandbox.
# Asks for the sandbox login, stores it only inside an Ansible Vault file, uses one free loopback,
# times one manual CLI change against RESTCONF and Ansible, and removes the loopback at the end.
# Usage, from ansible/ with the venv active:   bash e3_network.sh
set -uo pipefail
cd "$(dirname "$0")"
EV=../evidence
VP="$HOME/.nel_vault_pass"
stamp() { echo "--- $(date '+%Y-%m-%d %H:%M:%S') $*"; }
read -rp "Sandbox host [devnetsandboxiosxec9k.cisco.com]: " IOSXE_HOST
IOSXE_HOST=${IOSXE_HOST:-devnetsandboxiosxec9k.cisco.com}
read -rp "Sandbox username (from Access Details): " IOSXE_USER
read -rsp "Sandbox password (nothing shows as you type): " IOSXE_PASS; echo
export IOSXE_HOST IOSXE_USER IOSXE_PASS SHARED_LAB=true

rc() {  # tiny RESTCONF helper: rc GET|PATCH|DELETE [description]
python - "$@" <<'EOF'
import os, sys, json, requests
requests.packages.urllib3.disable_warnings()
h, a, n = os.environ["IOSXE_HOST"], (os.environ["IOSXE_USER"], os.environ["IOSXE_PASS"]), os.environ.get("LOOP_ID", "")
u = f"https://{h}/restconf/data/ietf-interfaces:interfaces/interface=Loopback{n}"
hd = {"Accept": "application/yang-data+json", "Content-Type": "application/yang-data+json"}
m = sys.argv[1]
body = json.dumps({"ietf-interfaces:interface": {"name": f"Loopback{n}", "description": sys.argv[2]}}) if m == "PATCH" else None
r = requests.request(m, u, auth=a, headers=hd, data=body, verify=False, timeout=30)
if m == "GET" and r.status_code == 200:
    print("RESTCONF description:", r.json()["ietf-interfaces:interface"][0].get("description"))
else:
    print(f"RESTCONF {m}: HTTP {r.status_code}")
EOF
}

echo "Finding a free loopback number..."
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

# AUT-03: credentials only ever stored encrypted. The vault password lives outside the repo.
umask 077
[ -s "$VP" ] || python -c 'import secrets; print(secrets.token_urlsafe(32))' > "$VP"
mkdir -p group_vars/iosxe
TMP=$(mktemp /tmp/nelvault.XXXXXX)
python -c 'import os, yaml; print(yaml.safe_dump({"vault_iosxe_user": os.environ["IOSXE_USER"], "vault_iosxe_pass": os.environ["IOSXE_PASS"]}), end="")' > "$TMP"
ansible-vault encrypt --vault-password-file "$VP" --output group_vars/iosxe/vault.yml "$TMP" >/dev/null; rm -f "$TMP"
umask 022
V=(--vault-password-file "$VP")
{ stamp "E3-02 vault file (first line) and plaintext search"
  head -1 group_vars/iosxe/vault.yml
  echo "Lines in the vault file containing the plaintext password: $(grep -cF -- "$IOSXE_PASS" group_vars/iosxe/vault.yml)"
  echo "Tracked/untracked files in the repo containing it: $(cd .. && grep -rlF --exclude-dir=.git -- "$IOSXE_PASS" . | wc -l | tr -d ' ')"; } | tee "$EV/E3-02_vault.txt"

{ stamp "E3-03 backup (AUT-01)"; ansible-playbook playbooks/backup.yml "${V[@]}"
  f=$(ls -t backups/*.cfg | head -1); ls -l "$f"; echo "lines: $(wc -l < "$f")"; shasum -a 256 "$f"; } 2>&1 | tee "$EV/E3-03_backup.txt"
{ stamp "E3-04 preview (--check --diff)"; ansible-playbook playbooks/network_standard.yml "${V[@]}" --check --diff; } 2>&1 | tee "$EV/E3-04_check-diff.txt"
{ stamp "E3-05 run 1"; time ansible-playbook playbooks/network_standard.yml "${V[@]}"; } 2>&1 | tee "$EV/E3-05_run1.txt"
{ stamp "E3-06 run 2 (expect changed=0)"; time ansible-playbook playbooks/network_standard.yml "${V[@]}"; rc GET; } 2>&1 | tee "$EV/E3-06_run2.txt"

echo
echo "=== MANUAL CHANGE (drift test + manual timing) ==="
echo "1. Open a NEW Terminal tab (Cmd+T) and get it ready with:   ssh $IOSXE_USER@$IOSXE_HOST"
echo "2. Come back here and press Enter, then IMMEDIATELY go to the new tab, press Enter there,"
echo "   paste the password, and type these lines one by one:"
echo "      configure terminal"
echo "      interface Loopback$LOOP_ID"
echo "      description changed by hand"
echo "      end"
echo "      exit"
read -rp "Press Enter here to START the timer... "; t0=$(date +%s)
read -rp "Press Enter here as soon as you have typed 'exit' in the other tab... "; t1=$(date +%s)
{ stamp "E3-07 manual CLI change (login + 4 lines) took $((t1 - t0)) s"; rc GET; } | tee "$EV/E3-07_manual.txt"
{ stamp "E3-08 drift correction (expect changed=1)"; time ansible-playbook playbooks/network_standard.yml "${V[@]}"; rc GET; } 2>&1 | tee "$EV/E3-08_drift.txt"
{ stamp "E3-09 the same one-line change through RESTCONF, timed"; time rc PATCH "changed by RESTCONF"; rc GET
  stamp "restore with Ansible"; time ansible-playbook playbooks/network_standard.yml "${V[@]}"; rc GET; } 2>&1 | tee "$EV/E3-09_restconf-timing.txt"
{ stamp "E3-10 negative: wrong password"; ansible-playbook playbooks/backup.yml "${V[@]}" -e vault_iosxe_pass=wrong-password; } 2>&1 | tee "$EV/E3-10_wrong-creds.txt"
{ stamp "Cleanup: remove Loopback$LOOP_ID from the shared switch"; rc DELETE; rc GET; } 2>&1 | tee "$EV/E3-12_cleanup.txt"
echo; echo "Network half done with Loopback$LOOP_ID. Evidence: $EV/E3-02 .. E3-12"
