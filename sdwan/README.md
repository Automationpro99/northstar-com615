# E5 - SD-WAN Manager, read-only (Sandbox-tested)
```bash
export SDWAN_URL=https://<manager-host> SDWAN_USER=... SDWAN_PASS=...
python sdwan_inventory.py | tee ../evidence/E5-04_inventory.txt
```
Never change templates, policies or devices in the shared sandbox.
