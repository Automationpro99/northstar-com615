# E2 - RESTCONF and NETCONF (Sandbox-tested)

Run everything in one go (asks for the sandbox credentials, picks a free loopback, saves E2-01..E2-09):
```bash
bash e2_run.sh
```
The individual steps it runs:
```bash
export IOSXE_HOST=... IOSXE_USER=... IOSXE_PASS=... LOOP_ID=77
python netconf_read.py caps | tee ../evidence/E2-02_caps.txt && pyang -f tree ietf-interfaces.yang | head -40 | tee -a ../evidence/E2-02_caps.txt
python restconf_change.py read   | tee ../evidence/E2-03_get.txt
python restconf_change.py put    | tee ../evidence/E2-04_put.txt
python netconf_read.py edit      | tee ../evidence/E2-06_netconf-edit.txt
python restconf_change.py bad    | tee ../evidence/E2-07_negative.txt
python restconf_change.py delete | tee ../evidence/E2-08_rollback.txt
export IOSXE_HOSTS=host1,host2; { time python multi_read.py ; } 2>&1 | tee ../evidence/E2-09_multi-read.txt
```
Also screenshot the CLI checks on the device (E2-01 baseline, E2-05 after PUT).
