#!/usr/bin/env bash
# E4 (DC-01, DC-02): NEL data-centre policy as code on Cisco's shared, always-on APIC sandbox.
# Builds one tenant of our own, runs the playbook twice (idempotency), reads the contract relations
# back with a separate Python check (not via Ansible), and tests a wrong password.
# The tenant is left in place so you can screenshot it in the APIC web page; remove it afterwards:
#     bash aci/e4_run.sh cleanup
# 'bash aci/e4_run.sh rerun' runs the playbook again after the port-22 fix (expect changed=0).
# 'bash aci/e4_run.sh why' shows the module's own before/after comparison for the tcp-22 and tcp-443 entries.
# 'bash aci/e4_run.sh diag' reads the filter entries as APIC stores them and runs the playbook a third time.
# Only our own tenant (description "COM615 Northstar PoC") is ever changed or deleted.
# Usage, from the project root with the venv active:   bash aci/e4_run.sh
set -uo pipefail
cd "$(dirname "$0")/.."
EV=evidence
stamp() { echo "--- $(date '+%Y-%m-%d %H:%M:%S') $*"; }

# A neutral tenant suffix, created once and reused, so the tenant name never carries a name or initials
# (anonymous marking). The playbook reads it from MY_INITIALS.
SUF_FILE=aci/tenant_suffix.txt
[ -s "$SUF_FILE" ] || python -c 'import secrets; print("C615" + secrets.token_hex(2).upper())' > "$SUF_FILE"
MY_INITIALS=$(cat "$SUF_FILE"); TENANT="NEL-$MY_INITIALS"

read -rp "APIC host [sandboxapicdc.cisco.com]: " APIC_HOST
APIC_HOST=${APIC_HOST:-sandboxapicdc.cisco.com}
read -rp "APIC username [admin]: " APIC_USER
APIC_USER=${APIC_USER:-admin}
read -rsp "APIC password (nothing shows as you type): " APIC_PASS; echo
export APIC_HOST APIC_USER APIC_PASS MY_INITIALS TENANT

apic() {  # apic check|relations|delete : direct APIC REST calls, independent of Ansible
python - "$1" <<'EOF'
import os, sys, requests
requests.packages.urllib3.disable_warnings()
h, u, p, t = (os.environ[k] for k in ("APIC_HOST", "APIC_USER", "APIC_PASS", "TENANT"))
s = requests.Session(); s.verify = False
try:
    r = s.post(f"https://{h}/api/aaaLogin.json", json={"aaaUser": {"attributes": {"name": u, "pwd": p}}}, timeout=30)
except requests.RequestException as e:
    print(f"CANNOT REACH {h}: {type(e).__name__}"); sys.exit(2)
if r.status_code != 200:
    print(f"LOGIN FAILED: HTTP {r.status_code}"); sys.exit(2)
mode = sys.argv[1]
d = s.get(f"https://{h}/api/node/mo/uni/tn-{t}.json", timeout=30).json().get("imdata", [])
state = "ABSENT" if not d else ("OURS" if d[0]["fvTenant"]["attributes"].get("descr") == "COM615 Northstar PoC" else "OTHER")
if mode == "check":
    print(state); sys.exit()
if mode == "entries":
    q = f"https://{h}/api/node/mo/uni/tn-{t}.json?query-target=subtree&target-subtree-class=vzEntry"
    for obj in s.get(q, timeout=30).json().get("imdata", []):
        a = obj["vzEntry"]["attributes"]
        print(f"  {a['dn'].split('/flt-')[1]:<18} prot={a['prot']:<4} dFromPort={a['dFromPort']:<6} dToPort={a['dToPort']}")
    sys.exit()
if mode == "delete":
    if state != "OURS":
        print(f"Not deleting {t}: state is {state}"); sys.exit(1)
    x = s.delete(f"https://{h}/api/node/mo/uni/tn-{t}.json", timeout=30)
    after = s.get(f"https://{h}/api/node/mo/uni/tn-{t}.json", timeout=30).json().get("imdata", [])
    print(f"DELETE {t}: HTTP {x.status_code}; tenant now {'ABSENT' if not after else 'STILL PRESENT'}"); sys.exit()
rows = []
q = f"https://{h}/api/node/mo/uni/tn-{t}.json?query-target=subtree&target-subtree-class=fvRsProv,fvRsCons"
for obj in s.get(q, timeout=30).json().get("imdata", []):
    cls, body = next(iter(obj.items()))
    a = body["attributes"]
    epg = a["dn"].split("/epg-")[1].split("/")[0]
    rows.append((epg, "provides" if cls == "fvRsProv" else "consumes", a["tnVzBrCPName"]))
print(f"Tenant {t}: EPG relations held by APIC")
for e, k, c in sorted(rows):
    print(f"  {e:<12} {k:<9} {c}")
print(f"Relations: {len(rows)}")
prov = {(c, e) for e, k, c in rows if k == "provides"}
cons = {(c, e) for e, k, c in rows if k == "consumes"}
pairs = sorted({(ce, pe, c) for c, ce in cons for c2, pe in prov if c2 == c})
print("Traffic the contracts allow (consumer -> provider):")
for ce, pe, c in pairs:
    print(f"  {ce} -> {pe} ({c})")
link = [x for x in pairs if {x[0], x[1]} == {"DevTest", "Production"}]
print("DevTest <-> Production allowed:", "YES" if link else "NO (isolated)")
EOF
}

if [ "${1:-}" = "diag" ]; then
  { stamp "E4-04 diagnosis: the filter entries exactly as APIC stores them"; apic entries
    stamp "E4-04 run 3 (does the tcp-22 entry report changed again?)"; time ansible-playbook aci/nel_tenant.yml; } 2>&1 | tee "$EV/E4-04_diag-run3.txt"
  exit
fi

if [ "${1:-}" = "rerun" ]; then
  { stamp "E4-07 run 4 after the fix (port 22 written as ssh; expect changed=0)"; time ansible-playbook aci/nel_tenant.yml
    stamp "E4-07 filter entries as APIC stores them after run 4"; apic entries; } 2>&1 | tee "$EV/E4-07_run4-after-fix.txt"
  exit
fi

if [ "${1:-}" = "why" ]; then
  { stamp "E4-04b diagnosis: the module's own comparison for tcp-22 (changes every run) and tcp-443 (does not)"
    ANSIBLE_DEPRECATION_WARNINGS=False ansible-playbook aci/diag_tcp22.yml; } 2>&1 | tee "$EV/E4-04b_why-tcp22.txt"
  exit
fi

if [ "${1:-}" = "cleanup" ]; then
  { stamp "E4-06 cleanup: remove our tenant $TENANT"; apic delete; } 2>&1 | tee -a "$EV/E4-06_cleanup.txt"
  exit
fi

case "$(apic check)" in
  ABSENT) ;;
  OURS) echo "$TENANT is already on the APIC from an earlier run. Remove it first:  bash aci/e4_run.sh cleanup"; exit 1;;
  OTHER) echo "Someone else has a tenant called $TENANT. Delete aci/tenant_suffix.txt for a new name and run again."; exit 1;;
  *) echo "Could not log in to $APIC_HOST. Check the host, username and password on the DevNet sandbox page."; exit 1;;
esac

ansible-galaxy collection list 2>/dev/null | grep -q '^cisco\.aci ' || ansible-galaxy collection install cisco.aci
{ ansible --version | head -1; ansible-galaxy collection list 2>/dev/null | grep '^cisco\.aci '; echo "Tenant: $TENANT"; } | tee "$EV/E4-00_versions.txt"
ansible-playbook aci/nel_tenant.yml --syntax-check >/dev/null || { echo "Playbook syntax check failed."; exit 1; }
{ stamp "E4-01 run 1 (builds tenant $TENANT)"; time ansible-playbook aci/nel_tenant.yml; } 2>&1 | tee "$EV/E4-01_run1.txt"
{ stamp "E4-02 run 2 (expect changed=0)"; time ansible-playbook aci/nel_tenant.yml; } 2>&1 | tee "$EV/E4-02_run2.txt"
{ stamp "E4-03 independent read-back of the contracts (Python REST calls, not Ansible)"; apic relations; } 2>&1 | tee "$EV/E4-03_relations.txt"
{ stamp "E4-05 negative: wrong password"; APIC_PASS=wrong-password ansible-playbook aci/nel_tenant.yml; } 2>&1 | tee "$EV/E4-05_wrong-creds.txt"
echo
echo "E4 done with tenant $TENANT. It is still on the APIC so you can screenshot it in the web page."
echo "Afterwards remove it with:   bash aci/e4_run.sh cleanup"
