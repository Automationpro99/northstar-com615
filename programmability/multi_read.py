"""E2: read hostname and interface config from several IOS XE devices in one run (CFG-03).
Set IOSXE_HOSTS to a comma-separated list, e.g. 192.168.56.101,172.16.30.2"""
import csv, os, time
import requests
requests.packages.urllib3.disable_warnings()  # lab only

AUTH = (os.environ["IOSXE_USER"], os.environ["IOSXE_PASS"])
HDRS = {"Accept": "application/yang-data+json"}
rows, start = [], time.time()
for host in os.environ["IOSXE_HOSTS"].split(","):
    base = f"https://{host.strip()}/restconf/data"
    try:
        name = requests.get(f"{base}/Cisco-IOS-XE-native:native/hostname", auth=AUTH,
                            headers=HDRS, verify=False, timeout=15).json()["Cisco-IOS-XE-native:hostname"]
        intfs = requests.get(f"{base}/ietf-interfaces:interfaces", auth=AUTH, headers=HDRS,
                             verify=False, timeout=15).json()["ietf-interfaces:interfaces"]["interface"]
        for i in intfs:
            addr = i.get("ietf-ip:ipv4", {}).get("address", [{}])[0].get("ip", "")
            rows.append([host, name, i["name"], i.get("enabled"), i.get("description", ""), addr])
    except Exception as exc:                      # one failed device must not stop the rest
        rows.append([host, "UNREACHABLE", "", "", str(exc)[:60], ""])
with open("inventory.csv", "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["host", "hostname", "interface", "enabled", "description", "ipv4"])
    w.writerows(rows)
for r in rows:
    print(" | ".join(str(x) for x in r))
print(f"\n{len(rows)} rows from {len(os.environ['IOSXE_HOSTS'].split(','))} device(s) in {time.time()-start:.1f} s")
