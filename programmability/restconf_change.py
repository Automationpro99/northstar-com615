"""E2: RESTCONF read -> change -> verify -> rollback on ietf-interfaces (CFG-01, CFG-02).
Usage: python restconf_change.py read | put | bad | delete"""
import json, os, sys
import requests
requests.packages.urllib3.disable_warnings()  # lab only: device uses a self-signed certificate

HOST = os.environ["IOSXE_HOST"]
AUTH = (os.environ["IOSXE_USER"], os.environ["IOSXE_PASS"])
LOOP = os.environ.get("LOOP_ID", "77")          # pick a number from 2-254 that is unique to you
BASE = f"https://{HOST}/restconf/data/ietf-interfaces:interfaces"
URL = f"{BASE}/interface=Loopback{LOOP}"
HDRS = {"Accept": "application/yang-data+json", "Content-Type": "application/yang-data+json"}
BODY = {"ietf-interfaces:interface": {
    "name": f"Loopback{LOOP}",
    "description": "NEL CFG-02 test - created by RESTCONF",
    "type": "iana-if-type:softwareLoopback",
    "enabled": True,
    "ietf-ip:ipv4": {"address": [{"ip": f"10.{LOOP}.0.1", "netmask": "255.255.255.0"}]}}}

def show(label, r):
    print(f"\n== {label}: HTTP {r.status_code} {r.reason}")
    if r.text:
        print(r.text[:800])

def call(method, url, auth=AUTH, body=None):
    return requests.request(method, url, auth=auth, headers=HDRS, verify=False, timeout=30,
                            data=json.dumps(body) if body else None)

step = sys.argv[1] if len(sys.argv) > 1 else "read"
if step == "read":
    show("GET all interfaces", call("GET", BASE))
elif step == "put":
    show("PUT 1 (create)", call("PUT", URL, body=BODY))
    show("PUT 2 (identical body)", call("PUT", URL, body=BODY))
    show("GET new loopback", call("GET", URL))
elif step == "bad":
    show("GET with wrong password", call("GET", BASE, auth=(AUTH[0], "wrong-password")))
    bad = json.loads(json.dumps(BODY))
    bad["ietf-interfaces:interface"]["ietf-ip:ipv4"]["address"][0]["ip"] = "10.999.0.1"
    show("PUT with invalid IP address", call("PUT", URL, body=bad))
    show("GET interface that does not exist", call("GET", f"{BASE}/interface=Loopback9999"))
elif step == "delete":
    show("DELETE (rollback)", call("DELETE", URL))
    show("GET after delete", call("GET", URL))
