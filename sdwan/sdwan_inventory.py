"""E5: read-only SD-WAN Manager investigation (WAN-01, MON-06). Sends no POST except the login."""
import json, os, time
import requests
requests.packages.urllib3.disable_warnings()  # lab only

BASE = os.environ["SDWAN_URL"].rstrip("/")   # the Manager origin from the sandbox page, e.g. https://host
s = requests.Session()
r = s.post(f"{BASE}/j_security_check", verify=False, timeout=30,
           data={"j_username": os.environ["SDWAN_USER"], "j_password": os.environ["SDWAN_PASS"]})
if r.status_code != 200 or "<html" in r.text.lower():
    raise SystemExit(f"Login failed: HTTP {r.status_code} (an HTML page back means the login was refused)")
s.headers["X-XSRF-TOKEN"] = s.get(f"{BASE}/dataservice/client/token", verify=False, timeout=30).text

t0 = time.time()
devices = s.get(f"{BASE}/dataservice/device", verify=False, timeout=30).json()["data"]
status = s.get(f"{BASE}/dataservice/network/status", verify=False, timeout=30).json()
print(f"{len(devices)} devices returned by one API call in {time.time() - t0:.2f} s\n")
for d in devices:
    print(f"{d.get('host-name', ''):<22}{d.get('personality', ''):<10}{d.get('device-model', ''):<24}"
          f"{d.get('reachability', ''):<14}{d.get('version', '')}")
print("\nNetwork status summary:")
for item in status.get("data", []):
    print(f"  {item.get('type')}: count={item.get('count')}")
with open("sdwan_devices.json", "w") as f:
    json.dump(devices, f, indent=2)
s.get(f"{BASE}/logout", verify=False, timeout=30)
