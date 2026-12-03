"""E5: read-only SD-WAN Manager investigation (WAN-01, MON-06).
Sends no POST except the login; never changes templates, policies or devices."""
import json, os, sys, time
from collections import Counter
import requests
requests.packages.urllib3.disable_warnings()  # lab only: the sandbox certificate is self-signed

BASE = os.environ["SDWAN_URL"].rstrip("/")
OUT = os.environ.get("SDWAN_JSON", "evidence/E5-01_devices.json")
s = requests.Session()
s.verify = False


def get(path):
    r = s.get(f"{BASE}{path}", timeout=60)
    try:
        return r.status_code, r.json()
    except ValueError:
        return r.status_code, None


t_login = time.time()
try:
    r = s.post(f"{BASE}/j_security_check", timeout=60,
               data={"j_username": os.environ["SDWAN_USER"], "j_password": os.environ["SDWAN_PASS"]})
except requests.RequestException as e:
    sys.exit(f"Cannot reach {BASE}: {type(e).__name__}")
tok = s.get(f"{BASE}/dataservice/client/token", timeout=60)
# A login only counts if the POST did not return a page AND the Manager then issues a short CSRF token.
# (E5-02a: on this Manager a refused login still returns HTTP 200 without a page, so the first check alone
# printed "Logged in" for a made-up user.)
ok = (r.status_code == 200 and "<html" not in r.text.lower()
      and tok.status_code == 200 and 0 < len(tok.text) < 200 and "<" not in tok.text)
if not ok:
    sys.exit(f"Login refused: POST HTTP {r.status_code} ({len(r.text)} bytes back); token request HTTP "
             f"{tok.status_code} ({tok.headers.get('Content-Type', '?')}, {len(tok.text)} bytes). Nothing else was sent.")
s.headers["X-XSRF-TOKEN"] = tok.text
print(f"Logged in to {BASE} in {time.time() - t_login:.2f} s")

t0 = time.time()
code, body = get("/dataservice/device")
dt = time.time() - t0
if code != 200 or not body or "data" not in body:
    sys.exit(f"Device list failed: HTTP {code} (no device data in the reply)")
devices = body["data"]
print(f"\n{len(devices)} devices returned by one API call (GET /dataservice/device) in {dt:.2f} s\n")
print(f"{'host-name':<22}{'role':<12}{'model':<24}{'site':<8}{'reachability':<14}version")
for d in sorted(devices, key=lambda d: (d.get("personality", ""), d.get("host-name", ""))):
    print(f"{d.get('host-name', ''):<22}{d.get('personality', ''):<12}{d.get('device-model', ''):<24}"
          f"{str(d.get('site-id', '')):<8}{d.get('reachability', ''):<14}{d.get('version', '')}")
print("\nBy role:", dict(Counter(d.get("personality", "?") for d in devices)))
print("By reachability:", dict(Counter(d.get("reachability", "?") for d in devices)))
print("Software versions:", dict(Counter(d.get("version", "?") for d in devices)))

code, body = get("/dataservice/device/counters")
print(f"\nOMP and BFD counters (GET /dataservice/device/counters): HTTP {code}")
if code == 200 and body and "data" in body:
    names = {d.get("system-ip"): d.get("host-name") for d in devices}
    tot = Counter()
    for c in body["data"]:
        for k in ("ompPeersUp", "ompPeersDown", "bfdSessionsUp", "bfdSessionsDown"):
            if isinstance(c.get(k), int):
                tot[k] += c[k]
        print(f"  {str(names.get(c.get('system-ip'), c.get('system-ip', '?'))):<22}"
              f"OMP up/down {c.get('ompPeersUp', '-')}/{c.get('ompPeersDown', '-')}   "
              f"BFD up/down {c.get('bfdSessionsUp', '-')}/{c.get('bfdSessionsDown', '-')}")
    print("  Totals:", dict(tot))
else:
    print("  not available from this Manager")

with open(OUT, "w") as f:
    json.dump(devices, f, indent=2)
print(f"\nFull device list saved to {OUT}")
s.get(f"{BASE}/logout", timeout=60)
print("Logged out.")
