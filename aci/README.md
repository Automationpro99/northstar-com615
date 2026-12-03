# E4 - ACI policy as code (Sandbox-tested)
Run from the project root with the venv active:
```bash
bash aci/e4_run.sh            # asks for the APIC sandbox login; builds, reruns, reads back, wrong-password test
bash aci/e4_run.sh cleanup    # afterwards: deletes our own tenant only
```
The tenant name is `NEL-` plus a neutral suffix saved in `aci/tenant_suffix.txt` (no names, for anonymous
marking). The sandbox is shared: the script refuses to touch a tenant it did not create.
Evidence: E4-00 versions, E4-01/02 runs, E4-03 independent read-back, E4-05 wrong password, E4-06 cleanup.
