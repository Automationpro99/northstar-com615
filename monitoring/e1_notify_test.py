#!/usr/bin/env python3
"""E1 notification test (MON-01, MON-05): how long from a service outage to the e-mail notice in an engineer's inbox?
Run from monitoring/ with the venv active, after `bash e1_notify_setup.sh` and giving the admin user an e-mail address.

  python -u e1_notify_test.py --runs 3     # timed: fault -> alarm -> e-mail notice
  python -u e1_notify_test.py --negative   # mail server stopped: is the alarm still raised, is the failure visible?

Faults are injected exactly as in E1-T1..T3 and E1-T7 (functions imported from e1_outage_test.py).
The Mailpit API (http://localhost:8025) stands in for the engineer's inbox. Timings are accurate to about +/-3 s.
Every run is appended to ../evidence/E1-notify-results.csv.
"""
import argparse, csv, os, subprocess, time
from datetime import datetime
import requests
import e1_outage_test as ot

MAIL = os.environ.get("MAILPIT_URL", "http://localhost:8025")
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "evidence", "E1-notify-results.csv")
T = ot.TESTS["service"]
POLL = 2


def inbox():
    r = requests.get(f"{MAIL}/api/v1/messages", timeout=10)
    r.raise_for_status()
    return r.json().get("messages") or []


def clear_inbox():
    requests.delete(f"{MAIL}/api/v1/messages", timeout=10).raise_for_status()


def about_web01(msg):
    text = f"{msg.get('Subject', '')} {msg.get('Snippet', '')}"
    return any(k in text for k in ("nel-web01", "10.99.0.21"))


def to_addresses(msg):
    return ", ".join(t.get("Address", "") for t in (msg.get("To") or []))


def new_alarm(before):
    for aid, (count, sev, a) in ot.matching(T["down"], T["label"]).items():
        if sev != "CLEARED" and (aid not in before or count != before[aid][0]):
            return aid
    return None


def wait_cleared(aid, timeout_s=300):
    start = time.time()
    while time.time() - start < timeout_s:
        if ot.matching(T["down"], T["label"]).get(aid, (None, ""))[1] == "CLEARED":
            return datetime.now()
        time.sleep(POLL)
    return None


def notifd_errors():
    cmd = ["docker", "exec", "horizon", "sh", "-c",
           "grep -iE 'MessagingException|Could not connect|Connection refused|connect timed out|failed' "
           "/opt/opennms/logs/notifd.log | tail -3"]
    return subprocess.run(cmd, capture_output=True, text=True).stdout.strip()


def record(row):
    new_file = not os.path.exists(OUT)
    with open(OUT, "a", newline="") as f:
        w = csv.writer(f)
        if new_file:
            w.writerow(["test", "run", "fault_at", "alarm_s", "email_s", "alarm_to_email_s", "to", "subject_or_note"])
        w.writerow(row)


def timed_run(n):
    before = ot.matching(T["down"], T["label"])
    clear_inbox()
    t_fault = datetime.now()
    subprocess.run(T["break"], check=True)
    print(f"\nRun {n}: fault injected at {t_fault:%H:%M:%S} (nel-web01 web service stopped)")
    t_alarm = t_mail = aid = None
    msg = {}
    deadline = time.time() + 10 * 60
    while time.time() < deadline and not (t_alarm and t_mail):
        if not t_alarm and (aid := new_alarm(before)):
            t_alarm = datetime.now()
            print(f"  ALARM   at {t_alarm:%H:%M:%S} -> {(t_alarm - t_fault).seconds} s after the fault")
        if not t_mail:
            hits = [m for m in inbox() if about_web01(m)]
            if hits:
                t_mail, msg = datetime.now(), hits[-1]
                print(f"  E-MAIL  at {t_mail:%H:%M:%S} -> {(t_mail - t_fault).seconds} s after the fault, "
                      f"to {to_addresses(msg)}: \"{msg.get('Subject', '')}\"")
        time.sleep(POLL)
    if not t_mail:
        print("  No e-mail within 10 min. Check the admin user's e-mail address and the bell icon, then rerun.")
    subprocess.run(T["fix"], check=True)
    t_clear = wait_cleared(aid) if aid else None
    print(f"  Restored; alarm {'cleared at ' + format(t_clear, '%H:%M:%S') if t_clear else 'not seen to clear'}")
    a_s = (t_alarm - t_fault).seconds if t_alarm else ""
    m_s = (t_mail - t_fault).seconds if t_mail else ""
    gap = (t_mail - t_alarm).seconds if (t_alarm and t_mail and t_mail >= t_alarm) else ""
    record(["notify", n, f"{t_fault:%Y-%m-%d %H:%M:%S}", a_s, m_s, gap, to_addresses(msg), msg.get("Subject", "")])
    return a_s, m_s


def negative_run():
    before = ot.matching(T["down"], T["label"])
    clear_inbox()
    subprocess.run(["docker", "stop", "nel-mail"], check=True, capture_output=True)
    t_fault = datetime.now()
    subprocess.run(T["break"], check=True)
    print(f"\nNegative run: mail server nel-mail stopped, fault injected at {t_fault:%H:%M:%S}")
    t_alarm = None
    deadline = time.time() + 10 * 60
    while time.time() < deadline and not t_alarm:
        if new_alarm(before):
            t_alarm = datetime.now()
            print(f"  ALARM at {t_alarm:%H:%M:%S} -> {(t_alarm - t_fault).seconds} s: monitoring still works without mail")
        time.sleep(POLL)
    print("  Waiting 2 min for OpenNMS to try to send the notice...")
    time.sleep(120)
    errs = notifd_errors()
    print("  Last mail errors in notifd.log:\n    " + (errs.replace("\n", "\n    ") if errs else "(none found)"))
    subprocess.run(T["fix"], check=True)
    subprocess.run(["docker", "start", "nel-mail"], check=True, capture_output=True)
    print("  Web service restored and mail server restarted; checking for late delivery for 90 s...")
    for _ in range(45):
        try:
            if any(about_web01(m) for m in inbox()):
                break
        except requests.RequestException:
            pass
        time.sleep(POLL)
    try:
        late = [m for m in inbox() if about_web01(m)]
    except requests.RequestException:
        late = []
    note = (f"{len(late)} notice(s) arrived after the mail server came back" if late
            else "no notice delivered for this outage")
    print(f"  Result: {note}.")
    record(["notify-negative", 1, f"{t_fault:%Y-%m-%d %H:%M:%S}",
            (t_alarm - t_fault).seconds if t_alarm else "", "", "", "", note + ("; error logged" if errs else "")])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--runs", type=int, default=3)
    ap.add_argument("--gap", type=int, default=180, help="seconds between runs (default 3 min)")
    ap.add_argument("--negative", action="store_true", help="run the mail-server-down test instead")
    args = ap.parse_args()
    ot.login()
    inbox()  # fail early if Mailpit is not running
    if args.negative:
        negative_run()
        return
    results = []
    for n in range(1, args.runs + 1):
        results.append(timed_run(n))
        if n < args.runs:
            print(f"  Next run in {args.gap // 60} min...")
            time.sleep(args.gap)
    a = [r[0] for r in results if r[0] != ""]
    m = [r[1] for r in results if r[1] != ""]
    if a and m:
        print(f"\nAlarm after {a} s (mean {sum(a) / len(a):.0f} s); e-mail after {m} s (mean {sum(m) / len(m):.0f} s). "
              f"Saved to evidence/E1-notify-results.csv")


if __name__ == "__main__":
    main()
