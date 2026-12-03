"""E6: Redfish power state (PRV-02). Read-only unless given GracefulShutdown or On (lecturer approval first)."""
import os, sys, time
import requests
requests.packages.urllib3.disable_warnings()  # lab only: iDRAC uses a self-signed certificate

HOST = f"https://{os.environ['IDRAC_HOST']}"
AUTH = (os.environ["IDRAC_USER"], os.environ["IDRAC_PASS"])
members = requests.get(f"{HOST}/redfish/v1/Systems", auth=AUTH, verify=False, timeout=30).json()["Members"]
SYS = HOST + members[0]["@odata.id"]          # discovered from the API, not assumed

def power():
    return requests.get(SYS, auth=AUTH, verify=False, timeout=30).json()["PowerState"]

print("System:", SYS, "| PowerState:", power())
if len(sys.argv) > 1:
    action = sys.argv[1]
    if action not in ("GracefulShutdown", "On"):
        raise SystemExit("Only GracefulShutdown or On are allowed. Never ForceOff.")
    r = requests.post(f"{SYS}/Actions/ComputerSystem.Reset", json={"ResetType": action},
                      auth=AUTH, verify=False, timeout=30)
    print("POST", action, "->", r.status_code)
    target, t0 = ("Off" if action == "GracefulShutdown" else "On"), time.time()
    while power() != target and time.time() - t0 < 600:   # a 2xx reply is not proof: poll until the state changes
        time.sleep(10)
    print(f"PowerState {power()} after {time.time() - t0:.0f} s")
