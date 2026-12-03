#!/usr/bin/env python3
"""E1 timed outage tests (MON-01, MON-02, MON-05). Run from monitoring/ with the venv active.

  python e1_outage_test.py service --runs 3   # stop HTTP on nel-web01; time the alarm and the clear
  python e1_outage_test.py node               # disconnect nel-srv01 from the network; time nodeDown and nodeUp

Asks for your OpenNMS admin password (nothing shows as you type) unless ONMS_PASS already holds the right one.
Every run is appended to ../evidence/E1-results.csv. Timings are accurate to about +/-5 s (the check interval).
"""
import argparse, csv, getpass, json, os, subprocess, sys, time
from datetime import datetime
import requests

BASE = os.environ.get("ONMS_URL", "http://localhost:8980/opennms")
AUTH = (os.environ.get("ONMS_USER", "admin"), os.environ.get("ONMS_PASS", ""))
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "evidence", "E1-results.csv")
POLL = 5

TESTS = {
    "service": {"label": "nel-web01", "down": "nodeLostService", "up": "nodeRegainedService",
                "break": ["docker", "exec", "nel-web01", "sh", "-c", "kill $(cat /tmp/web.pid)"],
                "fix": ["docker", "exec", "-d", "nel-web01", "sh", "-c",
                        "python3 -m http.server 80 --directory /srv & echo $! > /tmp/web.pid; wait"]},
    # Node test: unplug nel-srv01 from the network (like pulling its cable).
    # First attempt (3 Dec, 08:05) used "docker pause": it froze snmpd but the kernel still answered
    # ping, so ICMP stayed up and OpenNMS correctly reported only an SNMP service loss, never nodeDown.
    "node": {"label": "nel-srv01", "down": "nodeDown", "up": "nodeUp",
             "break": ["docker", "network", "disconnect", "nel-monitoring_nelnet", "nel-srv01"],
             "fix": ["docker", "network", "connect", "--ip", "10.99.0.22", "nel-monitoring_nelnet", "nel-srv01"]},
}

def now():
    return datetime.now()

def alarms():
    r = requests.get(f"{BASE}/rest/alarms", params={"limit": 0}, auth=AUTH,
                     headers={"Accept": "application/json"}, timeout=20)
    if r.status_code == 401:
        sys.exit("OpenNMS refused the login (401). Set ONMS_PASS to your new admin password.")
    r.raise_for_status()
    data = r.json()
    return data.get("alarm", []) if isinstance(data, dict) else data

def login():
    """Check the admin password against the REST API; ask for it (hidden) up to 3 times if missing or refused."""
    global AUTH
    for attempt in range(4):
        if AUTH[1]:
            r = requests.get(f"{BASE}/rest/alarms/count", auth=AUTH, timeout=20)
            if r.status_code == 200:
                print("Login OK.")
                return
            if r.status_code != 401:
                sys.exit(f"OpenNMS answered HTTP {r.status_code}. Is it still starting? Try again in a minute.")
            print(f"OpenNMS refused that password ({len(AUTH[1])} characters).")
        if attempt == 3:
            sys.exit("Still refused after 3 tries. Log in at http://localhost:8980/opennms to check the password.")
        AUTH = (AUTH[0], getpass.getpass("OpenNMS admin password (nothing shows as you type): "))

def matching(uei_part, label):
    """Alarms whose JSON mentions both the event type and the node label, keyed by alarm id."""
    found = {}
    for a in alarms():
        text = json.dumps(a)
        if uei_part in text and label in text:
            found[a.get("id")] = (a.get("count"), str(a.get("severity", "")).upper(), a)
    return found

def wait_for(pred, timeout_s, what):
    start = time.time()
    while time.time() - start < timeout_s:
        hit = pred()
        if hit:
            return hit
        time.sleep(POLL)
    print(f"  Gave up waiting for {what} after {timeout_s // 60} min. Check OpenNMS and the node's services.")
    return None

def run_once(kind, n, debug):
    t = TESTS[kind]
    before = matching(t["down"], t["label"])
    up_before = matching(t["up"], t["label"])
    t_fault = now()
    subprocess.run(t["break"], check=True)
    print(f"\nRun {n}: fault injected at {t_fault:%H:%M:%S} ({t['label']}, waiting for {t['down']})")

    def new_alarm():
        for aid, (count, sev, a) in matching(t["down"], t["label"]).items():
            if sev != "CLEARED" and (aid not in before or count != before[aid][0]):
                return aid, a
        return None
    hit = wait_for(new_alarm, 15 * 60, f"a {t['down']} alarm")
    t_alarm = now() if hit else None
    if hit:
        aid, a = hit
        print(f"  ALARM at {t_alarm:%H:%M:%S} -> detected in {(t_alarm - t_fault).seconds} s (alarm id {aid})")
        if debug:
            print(json.dumps(a, indent=2)[:1500])
        input("  Now screenshot the Alarms page (E1-05), click Acknowledge (E1-06), then press Enter to restore... ")
    t_fix = now()
    subprocess.run(t["fix"], check=True)
    print(f"  Restored at {t_fix:%H:%M:%S}, waiting for the alarm to clear")

    def cleared():
        if hit and matching(t["down"], t["label"]).get(hit[0], (None, ""))[1] == "CLEARED":
            return True
        for aid, (count, sev, a) in matching(t["up"], t["label"]).items():
            if aid not in up_before or count != up_before[aid][0]:
                return True
        return None
    ok = wait_for(cleared, 10 * 60, "the alarm to clear")
    t_clear = now() if ok else None
    if ok:
        print(f"  CLEARED at {t_clear:%H:%M:%S} -> {(t_clear - t_fix).seconds} s after restore. Screenshot it (E1-07).")
    row = [kind, n, f"{t_fault:%Y-%m-%d %H:%M:%S}",
           f"{t_alarm:%H:%M:%S}" if t_alarm else "", (t_alarm - t_fault).seconds if t_alarm else "",
           f"{t_fix:%H:%M:%S}", f"{t_clear:%H:%M:%S}" if t_clear else "",
           (t_clear - t_fix).seconds if t_clear else ""]
    new_file = not os.path.exists(OUT)
    with open(OUT, "a", newline="") as f:
        w = csv.writer(f)
        if new_file:
            w.writerow(["test", "run", "fault_at", "alarm_at", "detect_s", "restored_at", "cleared_at", "clear_s"])
        w.writerow(row)
    return row

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("kind", choices=TESTS)
    ap.add_argument("--runs", type=int, default=1)
    ap.add_argument("--gap", type=int, default=420, help="seconds between runs (default 7 min)")
    ap.add_argument("--debug", action="store_true", help="print the first matching alarm's JSON")
    args = ap.parse_args()
    login()  # ask for the password if needed; fail early if OpenNMS is unreachable
    rows = []
    for n in range(1, args.runs + 1):
        rows.append(run_once(args.kind, n, args.debug))
        if n < args.runs:
            print(f"  Next run in {args.gap // 60} min (spreads the tests across the polling cycle)...")
            time.sleep(args.gap)
    d = [r[4] for r in rows if r[4] != ""]
    if d:
        print(f"\nDetection times: {d} s, mean {sum(d) / len(d):.0f} s. Saved to evidence/E1-results.csv")

if __name__ == "__main__":
    main()
