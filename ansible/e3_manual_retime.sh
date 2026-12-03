#!/usr/bin/env bash
# E3-07b: clean re-time of the manual CLI change (the Table 5 manual baseline), three rounds.
# History: E3-07 (116 s) also counted time spent reading chat, and the first re-time attempt (09:11,
# E3-07b0) logged 1 s per round because the timer was started and stopped with no change in between.
# This version opens SSH itself, in the same tab: the timer starts when SSH starts and stops when you
# type exit, and a round only counts if RESTCONF then shows that round's new description.
# It removes any test loopback left by these scripts, creates one free test loopback, and deletes it
# at the end (also if you press Ctrl+C).
# Usage, from ansible/ with the venv active:   bash e3_manual_retime.sh
set -uo pipefail
cd "$(dirname "$0")"
EV=../evidence
OUT="$EV/E3-07b_manual-retime.txt"
stamp() { echo "--- $(date '+%Y-%m-%d %H:%M:%S') $*"; }
now() { python -c 'import time; print(f"{time.time():.1f}")'; }
read -rp "Sandbox host [devnetsandboxiosxec9k.cisco.com]: " IOSXE_HOST
IOSXE_HOST=${IOSXE_HOST:-devnetsandboxiosxec9k.cisco.com}
read -rp "Sandbox username (from Access Details): " IOSXE_USER
read -rsp "Sandbox password (nothing shows as you type): " IOSXE_PASS; echo
export IOSXE_HOST IOSXE_USER IOSXE_PASS

rc() {  # tiny RESTCONF helper: rc GET|PUT|DELETE|DESC
python - "$@" <<'EOF'
import os, sys, json, requests
requests.packages.urllib3.disable_warnings()
h, a, n = os.environ["IOSXE_HOST"], (os.environ["IOSXE_USER"], os.environ["IOSXE_PASS"]), os.environ.get("LOOP_ID", "")
u = f"https://{h}/restconf/data/ietf-interfaces:interfaces/interface=Loopback{n}"
hd = {"Accept": "application/yang-data+json", "Content-Type": "application/yang-data+json"}
m = sys.argv[1]
body = None
if m == "PUT":
    body = json.dumps({"ietf-interfaces:interface": {"name": f"Loopback{n}", "description": "NEL standard - managed by Ansible",
                       "type": "iana-if-type:softwareLoopback", "enabled": True}})
r = requests.request("GET" if m == "DESC" else m, u, auth=a, headers=hd, data=body, verify=False, timeout=30)
if m == "DESC":
    print(r.json()["ietf-interfaces:interface"][0].get("description", "") if r.status_code == 200 else f"HTTP {r.status_code}")
elif m == "GET" and r.status_code == 200:
    print("RESTCONF description:", r.json()["ietf-interfaces:interface"][0].get("description"))
else:
    print(f"RESTCONF {m}: HTTP {r.status_code}")
EOF
}

echo "Checking for test loopbacks left by these scripts, and finding a free number..."
LOOP_ID=$(python - <<'EOF'
import os, sys, requests
requests.packages.urllib3.disable_warnings()
h, a = os.environ["IOSXE_HOST"], (os.environ["IOSXE_USER"], os.environ["IOSXE_PASS"])
hd = {"Accept": "application/yang-data+json"}
ours = lambda d: d.startswith("NEL standard - managed by Ansible") or d.startswith("changed by hand") or d == "changed by RESTCONF"
free = None
for n in range(177, 200):
    u = f"https://{h}/restconf/data/ietf-interfaces:interfaces/interface=Loopback{n}"
    r = requests.get(u, auth=a, headers=hd, verify=False, timeout=30)
    if r.status_code == 401: print("AUTH"); sys.exit()
    if r.status_code == 200:
        d = r.json()["ietf-interfaces:interface"][0].get("description", "")
        if ours(d):
            x = requests.delete(u, auth=a, headers=hd, verify=False, timeout=30)
            print(f"Removed leftover Loopback{n} ('{d}'): HTTP {x.status_code}", file=sys.stderr)
            r.status_code = 404 if x.status_code in (200, 204) else r.status_code
    if r.status_code == 404 and free is None: free = n
print(free if free is not None else "")
EOF
)
case "$LOOP_ID" in
  AUTH) echo "The sandbox refused the username/password (401). Check Access Details and run again."; exit 1;;
  ''|*[!0-9]*) echo "Could not reach RESTCONF on $IOSXE_HOST. Is the sandbox launched?"; exit 1;;
esac
export LOOP_ID
trap 'echo; echo "Stopped early - removing Loopback$LOOP_ID"; rc DELETE; exit 1' INT

{ stamp "E3-07b setup: create Loopback$LOOP_ID with the standard description"; rc PUT; rc GET; } | tee "$OUT"
times=(); i=1
while [ "$i" -le 3 ]; do
  echo
  echo "=== ROUND $i of 3 ==="
  echo "Read this first. When you press Enter, the timer starts and SSH opens HERE, in this tab."
  echo "Paste the password, then type these lines one by one:"
  echo "      configure terminal"
  echo "      interface Loopback$LOOP_ID"
  echo "      description changed by hand $i"
  echo "      end"
  echo "      exit"
  echo "The timer stops by itself when you type exit. Do nothing else in between."
  read -rp "Press Enter to START round $i... "
  t0=$(now)
  ssh -o StrictHostKeyChecking=accept-new "$IOSXE_USER@$IOSXE_HOST"
  t1=$(now)
  d=$(python -c "print(round($t1 - $t0, 1))")
  got=$(rc DESC)
  if [ "$got" = "changed by hand $i" ]; then
    { stamp "Round $i: SSH login + 4 lines took $d s"; echo "RESTCONF description: $got (check OK)"; } | tee -a "$OUT"
    times+=("$d"); i=$((i + 1))
  else
    stamp "Round $i NOT counted ($d s): RESTCONF shows '$got', expected 'changed by hand $i'. Repeating this round." | tee -a "$OUT"
  fi
done
{ stamp "Rounds: ${times[*]} s; mean $(python -c "import sys; v=[float(x) for x in sys.argv[1:]]; print(round(sum(v)/len(v), 1))" "${times[@]}") s"
  stamp "Cleanup: remove Loopback$LOOP_ID from the shared switch"; rc DELETE; rc GET; } | tee -a "$OUT"
trap - INT
echo; echo "Re-time done. Evidence: $OUT"
